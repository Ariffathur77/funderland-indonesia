# app.py
from sanic import Sanic, response
from sanic.request import Request
from tortoise.contrib.sanic import register_tortoise
from tortoise.exceptions import DoesNotExist
from .models import User
from .schemas import UserCreate, UserUpdate, UserOut
from pydantic import ValidationError
from .config import TORTOISE_ORM

app = Sanic("users_api")

# Health check
@app.get("/")
async def index(request):
    return response.json({"status": "ok", "service": "users_api"})

# Create
@app.post("/users")
async def create_user(request: Request):
    if not request.json:
        return response.json({"error": "invalid json"}, status=400)
    try:
        payload = UserCreate(**request.json)
    except ValidationError as e:
        return response.json({"error": e.errors()}, status=400)

    user = await User.create(**payload.dict(exclude_unset=True))
    return response.json(UserOut.from_orm(user).dict(), status=201)

# List
@app.get("/users")
async def list_users(request):
    users = await User.all()
    data = [UserOut.from_orm(u).dict() for u in users]
    return response.json(data)

# Retrieve
@app.get("/users/<user_id:int>")
async def get_user(request, user_id: int):
    try:
        user = await User.get(id=user_id)
    except DoesNotExist:
        return response.json({"error": "user not found"}, status=404)
    return response.json(UserOut.from_orm(user).dict())

# Update
@app.put("/users/<user_id:int>")
async def update_user(request, user_id: int):
    if not request.json:
        return response.json({"error": "invalid json"}, status=400)
    try:
        payload = UserUpdate(**request.json)
    except ValidationError as e:
        return response.json({"error": e.errors()}, status=400)

    try:
        user = await User.get(id=user_id)
    except DoesNotExist:
        return response.json({"error": "user not found"}, status=404)

    data = payload.dict(exclude_unset=True)
    for k, v in data.items():
        setattr(user, k, v)
    await user.save()
    return response.json(UserOut.from_orm(user).dict())

# Delete
@app.delete("/users/<user_id:int>")
async def delete_user(request, user_id: int):
    deleted = await User.filter(id=user_id).delete()
    if not deleted:
        return response.json({"error": "user not found"}, status=404)
    return response.json({"status": "deleted"})

# Register Tortoise ORM
register_tortoise(
    app,
    config=TORTOISE_ORM,
    generate_schemas=False,  # gunakan Aerich
)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, access_log=True)
