# schemas.py
from pydantic import BaseModel, EmailStr
from typing import Optional

class UserBase(BaseModel):
    code: Optional[str]
    username: Optional[str]
    name: Optional[str]
    email: Optional[EmailStr]
    is_active: Optional[bool] = True
    location_id: Optional[int]

class UserCreate(UserBase):
    password: str
    confirmPassword: Optional[str]

class UserUpdate(UserBase):
    password: Optional[str]

class UserOut(UserBase):
    id: int

    class Config:
        from_attributes = True
