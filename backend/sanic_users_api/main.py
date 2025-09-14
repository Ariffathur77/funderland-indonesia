from fastapi import FastAPI
from pydantic import BaseModel
from typing import List

app = FastAPI(title="Funderland API", version="1.0.0")

# ----- Contoh Schema -----
class User(BaseModel):
    id: int
    name: str
    email: str
    is_active: bool = True

# Dummy database
fake_users_db = [
    {"id": 1, "name": "Admin", "email": "admin@example.com", "is_active": True}
]

# ----- Routes -----
@app.get("/")
def healthcheck():
    return {"status": "ok", "service": "funderland-backend"}

@app.get("/users", response_model=List[User])
def list_users():
    return fake_users_db

@app.post("/users", response_model=User)
def create_user(user: User):
    fake_users_db.append(user.dict())
    return user
