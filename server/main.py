import os

from fastapi import FastAPI, Depends, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, update, delete
from typing import List, Optional
import uuid
from datetime import datetime
import asyncio
from contextlib import asynccontextmanager
from fastapi import WebSocket, WebSocketDisconnect
from typing import Dict, Set
import json
import aiohttp
import hashlib
import hmac

from database import engine, get_db, Base
from models import MenuItem as MenuItemModel, Order as OrderModel, User as UserModel, OrderStatusEnum
from schemas import (
    MenuItemCreate, MenuItemUpdate, MenuItemResponse,
    OrderCreate, OrderResponse, OrderStatus,
    UserCreate, UserLogin, UserResponse
)

# ============ КОНФИГУРАЦИЯ СБП ============
# Добавьте эти переменные в .env файл
SBP_MERCHANT_ID = os.getenv("SBP_MERCHANT_ID", "")  # Выдаст банк
SBP_API_KEY = os.getenv("SBP_API_KEY", "")  # Выдаст банк
SBP_API_URL = os.getenv("SBP_API_URL", "")  # Уточните у банка

# ============ MODELS FOR PAYMENT ============
class PaymentRequest(BaseModel):
    order_id: int

class PaymentResponse(BaseModel):
    payment_url: str
    amount: int

# ============ CONNECTION MANAGER ============
class ConnectionManager:
    def __init__(self):
        self.active_connections: Dict[str, Set[WebSocket]] = {
            "admin": set(),
            "kitchen": set()
        }
    
    async def connect(self, websocket: WebSocket, client_type: str):
        await websocket.accept()
        if client_type in self.active_connections:
            self.active_connections[client_type].add(websocket)
            print(f"✅ {client_type} connected. Total: {len(self.active_connections[client_type])}")
    
    def disconnect(self, websocket: WebSocket, client_type: str):
        if client_type in self.active_connections:
            self.active_connections[client_type].discard(websocket)
            print(f"❌ {client_type} disconnected. Remaining: {len(self.active_connections[client_type])}")
    
    async def broadcast(self, message: dict, target_type: str = None):
        if 'event' not in message:
            if 'type' in message:
                message['event'] = message['type']
            else:
                message['event'] = 'notification'
        
        if target_type:
            for connection in self.active_connections.get(target_type, []):
                try:
                    await connection.send_json(message)
                except:
                    pass
        else:
            for connections in self.active_connections.values():
                for connection in connections:
                    try:
                        await connection.send_json(message)
                    except:
                        pass

manager = ConnectionManager()

# ============ LIFESPAN ============
@asynccontextmanager
async def lifespan(app: FastAPI):
    # Create tables
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    
    admin_email = os.getenv("ADMIN_EMAIL")
    admin_password = os.getenv("ADMIN_PASSWORD")
    if bool(admin_email) != bool(admin_password):
        raise RuntimeError("Set both ADMIN_EMAIL and ADMIN_PASSWORD to create an administrator")

    if admin_email and admin_password:
        async for db in get_db():
            result = await db.execute(select(UserModel).where(UserModel.email == admin_email))
            admin = result.scalar_one_or_none()
            if admin is None:
                db.add(UserModel(email=admin_email, password=admin_password, is_admin=1))
                await db.commit()
            break

    yield
    
    # Cleanup
    await engine.dispose()

# ============ FASTAPI APP ============
app = FastAPI(lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ============ HELPER FUNCTIONS ============
async def generate_sbp_payment_link(order_id: str, amount: int, description: str) -> str:
    """
    Генерация ссылки на оплату через API банка
    amount - в рублях (или копейках - зависит от банка)
    """
    # Если нет API ключей - возвращаем тестовую ссылку
    if not SBP_API_URL or not SBP_API_KEY:
        print("⚠️ SBP не настроен. Используется тестовая ссылка")
        return f"https://qr.nspk.ru/test?order={order_id}"
    
    async with aiohttp.ClientSession() as session:
        payload = {
            "merchantId": SBP_MERCHANT_ID,
            "orderId": order_id,
            "amount": amount,
            "currency": "RUB",
            "description": description,
            "qrType": "DYNAMIC",
            "expiration": 3600
        }
        
        signature = hmac.new(
            SBP_API_KEY.encode(),
            json.dumps(payload).encode(),
            hashlib.sha256
        ).hexdigest()
        
        headers = {
            "Content-Type": "application/json",
            "X-Signature": signature,
            "X-MerchantId": SBP_MERCHANT_ID
        }
        
        async with session.post(SBP_API_URL, json=payload, headers=headers) as resp:
            data = await resp.json()
            return data.get("paymentUrl", data.get("qrUrl", ""))

# ============ AUTH (Simple) ============
async def get_current_user(email: str, password: str, db: AsyncSession):
    result = await db.execute(select(UserModel).where(UserModel.email == email))
    user = result.scalar_one_or_none()
    if user and user.password == password:
        return user
    return None

# ============ MENU ENDPOINTS ============
@app.get("/api/menu", response_model=List[MenuItemResponse])
async def get_menu(db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(MenuItemModel))
    items = result.scalars().all()
    return items

@app.post("/api/menu")
async def add_menu_item(item: MenuItemCreate, db: AsyncSession = Depends(get_db)):
    db_item = MenuItemModel(**item.model_dump())
    db.add(db_item)
    await db.commit()
    await db.refresh(db_item)
    await manager.broadcast({"event": "menu_updated", "data": "menu changed"}, None)
    return db_item

@app.put("/api/menu/{item_id}")
async def update_menu_item(item_id: int, item: MenuItemUpdate, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(MenuItemModel).where(MenuItemModel.id == item_id))
    db_item = result.scalar_one_or_none()
    if not db_item:
        raise HTTPException(status_code=404, detail="Item not found")
    
    for key, value in item.model_dump(exclude_unset=True).items():
        setattr(db_item, key, value)
    
    await db.commit()
    await db.refresh(db_item)
    await manager.broadcast({"event": "menu_updated", "data": "menu changed"}, None)
    return db_item

@app.delete("/api/menu/{item_id}")
async def delete_menu_item(item_id: int, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(MenuItemModel).where(MenuItemModel.id == item_id))
    db_item = result.scalar_one_or_none()
    if not db_item:
        raise HTTPException(status_code=404, detail="Item not found")
    
    await db.delete(db_item)
    await db.commit()
    await manager.broadcast({"event": "menu_updated", "data": "menu changed"}, None)
    return {"message": "Deleted"}

# ============ ORDER ENDPOINTS ============
@app.post("/api/orders")
async def create_order(order: OrderCreate, db: AsyncSession = Depends(get_db)):
    order_id = f"ORD-{uuid.uuid4().hex[:8].upper()}"
    total_price = sum(item.price * item.quantity for item in order.items)
    
    items_list = []
    for item in order.items:
        items_list.append({
            "id": item.id,
            "name": item.name,
            "price": item.price,
            "quantity": item.quantity,
            "description": item.description
        })
    
    db_order = OrderModel(
        order_id=order_id,
        items=items_list,
        total_price=total_price,
        status=OrderStatusEnum.pending,
        qr_code=f"http://localhost:3000/order/{order_id}"
    )
    
    db.add(db_order)
    await db.commit()
    await db.refresh(db_order)
    
    for item in order.items:
        result = await db.execute(select(MenuItemModel).where(MenuItemModel.id == item.id))
        menu_item = result.scalar_one_or_none()
        if menu_item and menu_item.quantity >= item.quantity:
            menu_item.quantity -= item.quantity
            await db.commit()
    
    await manager.broadcast({
        "event": "new_order",
        "order_id": db_order.order_id,
        "id": db_order.id,
        "total_price": db_order.total_price,
        "status": db_order.status.value
    }, None)
    
    return db_order

# ============ PAYMENT ENDPOINTS ============
@app.post("/api/payment/create", response_model=PaymentResponse)
async def create_payment_link(
    request: PaymentRequest,
    db: AsyncSession = Depends(get_db),
):
    # 1. Получаем заказ из БД (не доверяем клиенту!)
    result = await db.execute(select(OrderModel).where(OrderModel.id == request.order_id))
    order = result.scalar_one_or_none()
    if not order:
        raise HTTPException(404, "Order not found")
    
    # 2. Сумма уже есть в БД (рассчитана сервером при создании)
    amount = order.total_price
    
    # 3. Генерируем ссылку через API банка
    payment_url = await generate_sbp_payment_link(
        order_id=order.order_id,
        amount=amount,
        description=f"Order {order.order_id}"
    )
    
    # 4. Сохраняем ссылку в заказ
    order.payment_url = payment_url
    await db.commit()
    
    return PaymentResponse(payment_url=payment_url, amount=order.total_price)

@app.post("/api/payment/webhook")
async def payment_webhook(request: Request, db: AsyncSession = Depends(get_db)):
    """Банк позвонит сюда, когда пользователь оплатит"""
    body = await request.json()
    
    order_id = body.get("orderId")
    payment_status = body.get("status")
    
    if payment_status == "SUCCESS":
        result = await db.execute(select(OrderModel).where(OrderModel.order_id == order_id))
        order = result.scalar_one_or_none()
        if order:
            order.payment_status = "paid"
            await db.commit()
            
            await manager.broadcast({
                "event": "payment_success",
                "order_id": order.order_id
            }, None)
    
    return {"status": "ok"}

@app.get("/api/orders/active")
async def get_active_orders(db: AsyncSession = Depends(get_db)):
    result = await db.execute(
        select(OrderModel).where(
            OrderModel.status.in_([OrderStatusEnum.pending, OrderStatusEnum.preparing, OrderStatusEnum.ready])
        ).order_by(OrderModel.order_time.asc())
    )
    orders = result.scalars().all()
    return orders

@app.get("/api/orders/all")
async def get_all_orders(
    status: Optional[str] = Query(None, description="Filter by status: pending, preparing, ready, delivered"),
    db: AsyncSession = Depends(get_db)
):
    query = select(OrderModel).order_by(OrderModel.order_time.desc())
    
    if status:
        try:
            status_enum = OrderStatusEnum(status)
            query = query.where(OrderModel.status == status_enum)
        except ValueError:
            pass
    
    result = await db.execute(query)
    orders = result.scalars().all()
    return orders

@app.patch("/api/orders/{order_id}/status")
async def update_order_status(order_id: int, status_update: dict, db: AsyncSession = Depends(get_db)):
    new_status = status_update.get('status')
    if not new_status:
        raise HTTPException(status_code=400, detail="Status field required")
    
    result = await db.execute(select(OrderModel).where(OrderModel.id == order_id))
    order = result.scalar_one_or_none()
    if not order:
        raise HTTPException(status_code=404, detail="Order not found")
    
    old_status = order.status.value
    order.status = OrderStatusEnum(new_status)
    await db.commit()
    
    await manager.broadcast({
        "event": "order_status_changed",
        "order_id": order.order_id,
        "id": order.id,
        "old_status": old_status,
        "new_status": new_status
    }, None)
    
    return {"message": f"Status updated from {old_status} to {new_status}"}

@app.delete("/api/orders/history")
async def clear_order_history(db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(OrderModel).where(OrderModel.status == OrderStatusEnum.delivered))
    old_orders = result.scalars().all()
    
    for order in old_orders:
        await db.delete(order)
    
    await db.commit()
    
    await manager.broadcast({
        "event": "history_cleared",
        "count": len(old_orders)
    }, None)
    
    return {"message": f"Deleted {len(old_orders)} orders"}

# ============ AUTH ENDPOINTS ============
@app.post("/api/auth/login")
async def login(login: UserLogin, db: AsyncSession = Depends(get_db)):
    user = await get_current_user(login.email, login.password, db)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid credentials")
    
    token = f"token_{user.id}_{uuid.uuid4().hex[:16]}"
    
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "email": user.email,
            "is_admin": bool(user.is_admin)
        }
    }

@app.post("/api/auth/register")
async def register(user: UserCreate, db: AsyncSession = Depends(get_db)):
    result = await db.execute(select(UserModel).where(UserModel.email == user.email))
    existing = result.scalar_one_or_none()
    if existing:
        raise HTTPException(status_code=400, detail="Email already registered")
    
    db_user = UserModel(
        email=user.email,
        password=user.password,
        is_admin=0
    )
    db.add(db_user)
    await db.commit()
    await db.refresh(db_user)
    
    return {
        "id": db_user.id,
        "email": db_user.email,
        "is_admin": False
    }

# ============ WEBSOCKET ============
@app.websocket("/ws/{client_type}")
async def websocket_endpoint(websocket: WebSocket, client_type: str):
    if client_type not in ["admin", "kitchen"]:
        await websocket.close()
        return
    
    await manager.connect(websocket, client_type)
    
    await websocket.send_json({
        "event": "connected",
        "client_type": client_type,
        "message": f"Connected as {client_type}"
    })
    
    try:
        while True:
            data = await websocket.receive_text()
            try:
                message = json.loads(data)
                print(f"Received from {client_type}: {message}")
                await websocket.send_json({
                    "event": "echo",
                    "received": message
                })
            except:
                pass
    except WebSocketDisconnect:
        manager.disconnect(websocket, client_type)
    except Exception as e:
        print(f"WebSocket error: {e}")
        manager.disconnect(websocket, client_type)

# ============ HEALTH CHECK ============
@app.get("/health")
async def health_check():
    return {"status": "ok", "timestamp": datetime.now().isoformat()}

if __name__ == "__main__":
    import uvicorn

    uvicorn.run("main:app", host="127.0.0.1", port=8000)
