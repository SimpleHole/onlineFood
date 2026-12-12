from pydantic import BaseModel
from typing import List, Dict, Any, Optional
from datetime import datetime
from enum import Enum

class OrderStatus(str, Enum):
    pending = "pending"
    preparing = "preparing"
    ready = "ready"
    delivered = "delivered"

class MenuItemCreate(BaseModel):
    name: str
    price: int
    description: str = ""
    quantity: int = 0

class MenuItemUpdate(BaseModel):
    name: Optional[str] = None
    price: Optional[int] = None
    description: Optional[str] = None
    quantity: Optional[int] = None

class MenuItemResponse(BaseModel):
    id: int
    name: str
    price: int
    description: str
    quantity: int
    
    class Config:
        from_attributes = True

class OrderItem(BaseModel):
    id: int
    name: str
    price: int
    quantity: int
    description: str = ""

class OrderCreate(BaseModel):
    items: List[OrderItem]

class OrderResponse(BaseModel):
    id: int
    order_id: str
    items: List[Dict[str, Any]]
    total_price: int
    status: OrderStatus
    order_time: datetime
    qr_code: str = ""
    payment_status: Optional[str] = "pending"  # ← добавить
    
    class Config:
        from_attributes = True

class UserCreate(BaseModel):
    email: str
    password: str

class UserLogin(BaseModel):
    email: str
    password: str

class UserResponse(BaseModel):
    id: int
    email: str
    is_admin: bool
    
    class Config:
        from_attributes = True
