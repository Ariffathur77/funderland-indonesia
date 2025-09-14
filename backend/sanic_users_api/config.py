TORTOISE_ORM = {
    "connections": {"default": "sqlite://db.sqlite3"},
    "apps": {
        "models": {
            "models": ["backend.sanic_users_api.models", "aerich.models"],
            "default_connection": "default",
        },
    },
}
