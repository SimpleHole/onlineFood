from sqlalchemy import Column, Integer, String, Float, DateTime, Enum, JSON, ForeignKey
from sqlalchemy.orm import relationship
from datetime import datetime
import enum
from database import Base

class OrderStatusEnum(enum.Enum):
    pending = "pending"
    preparing = "preparing"
    ready = "ready"
    delivered = "delivered"

class MenuItem(Base):
    __tablename__ = "menu_items"
    
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(200), nullable=False)
    price = Column(Integer, nullable=False)
    description = Column(String(500), default="")
    quantity = Column(Integer, default=0)

class Order(Base):
    __tablename__ = "orders"
    
    id = Column(Integer, primary_key=True, index=True)
    order_id = Column(String(50), unique=True, nullable=False)
    items = Column(JSON, nullable=False)  # Stores list of items with name, price, quantity
    total_price = Column(Integer, nullable=False)
    status = Column(Enum(OrderStatusEnum), default=OrderStatusEnum.pending)
    order_time = Column(DateTime, default=datetime.now)
    qr_code = Column(String(500), default="")
    payment_url = Column(String(500), default="")  # Ссылка на оплату
    payment_status = Column(String(50), default="pending")  # pending/paid/failed

class User(Base):
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    email = Column(String(200), unique=True, nullable=False)
    password = Column(String(200), nullable=False)  # Plain text for simplicity
    is_admin = Column(Integer, default=0)  # 0=user, 1=admin
