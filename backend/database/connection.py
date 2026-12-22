import os

import certifi
from dotenv import load_dotenv
from motor.motor_asyncio import AsyncIOMotorClient, AsyncIOMotorDatabase

load_dotenv()

MONGODB_URL = os.getenv("MONGODB_URL", "mongodb://localhost:27017")
MONGODB_DB = os.getenv("MONGODB_DB", "vynk")

_client: AsyncIOMotorClient | None = None
_db: AsyncIOMotorDatabase | None = None


async def connect_to_db() -> None:
    global _client, _db
    try:
        client_kwargs: dict = {"serverSelectionTimeoutMS": 10000}
        if MONGODB_URL.startswith("mongodb+srv://") or "tls=true" in MONGODB_URL.lower():
            client_kwargs["tlsCAFile"] = certifi.where()
        _client = AsyncIOMotorClient(MONGODB_URL, **client_kwargs)
        _db = _client[MONGODB_DB]
        
        # Verify connection
        await _client.admin.command('ping')
        
        # Drop legacy single-photo unique index on user_id if present so users can have multiple photos
        try:
            await _db.profile_photos.drop_index("user_id_1")
        except Exception:
            pass

        # Create indexes
        await _db.users.create_index("email", unique=True)
        await _db.users.create_index("username", unique=True, sparse=True)
        await _db.users.create_index("mbti")
        await _db.profile_photos.create_index("photo_id", unique=True, sparse=True)
        await _db.profile_photos.create_index("user_id")
        await _db.chat_images.create_index("image_id", unique=True)
        await _db.notifications.create_index([("user_id", 1), ("created_at", -1)])
        await _db.swipe_actions.create_index([("target_user_id", 1), ("action", 1)])
        await _db.device_push_tokens.create_index(
            [("user_id", 1), ("device_id", 1)],
            unique=True,
        )
        await _db.device_push_tokens.create_index([("user_id", 1), ("enabled", 1)])
        await _db.device_push_tokens.create_index("fcm_token")
        await _db.call_sessions.create_index("call_id", unique=True)
        await _db.call_sessions.create_index([("recipient_id", 1), ("status", 1)])
        print("✓ Database connected successfully")
    except Exception as e:
        print(f"✗ Database connection failed: {e}")
        print("  Set MONGODB_URL environment variable in Railway")
        raise


async def close_db() -> None:
    global _client, _db
    if _client is not None:
        _client.close()
    _client = None
    _db = None


def get_db() -> AsyncIOMotorDatabase:
    if _db is None:
        raise RuntimeError("Database is not connected")
    return _db
