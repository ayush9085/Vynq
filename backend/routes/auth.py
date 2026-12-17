from fastapi import APIRouter, Depends, HTTPException, status
from pymongo.errors import DuplicateKeyError

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        AuthResponse,
        ChangePasswordRequest,
        LoginRequest,
        RegisterRequest,
        normalize_username,
        validate_username,
    )
    from ..security import create_access_token, hash_password, verify_password
    from .user import get_current_user_id
else:
    from database.connection import get_db
    from database.models import (
        AuthResponse,
        ChangePasswordRequest,
        LoginRequest,
        RegisterRequest,
        normalize_username,
        validate_username,
    )
    from security import create_access_token, hash_password, verify_password
    from routes.user import get_current_user_id

router = APIRouter(prefix="/api/auth", tags=["auth"])


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterRequest):
    db = get_db()

    doc = {
        "email": payload.email.lower().strip(),
        "first_name": payload.first_name.strip(),
        "last_name": payload.last_name.strip(),
        "password_hash": hash_password(payload.password),
        "interests": [],
        "responses": {},
        "mbti": None,
        "mbti_confidence": None,
        "keyword_counts": {},
    }

    if payload.username is not None and payload.username.strip():
        ok, clean_username, err = validate_username(payload.username)
        if not ok or not clean_username:
            raise HTTPException(status_code=400, detail=err or "Invalid username")
        existing = await db.users.find_one({"username": clean_username})
        if existing:
            raise HTTPException(status_code=409, detail="Username already taken")
        doc["username"] = clean_username

    try:
        result = await db.users.insert_one(doc)
    except DuplicateKeyError as exc:
        if "username" in str(exc):
            raise HTTPException(status_code=409, detail="Username already taken")
        raise HTTPException(status_code=409, detail="Email already registered")

    user_id = str(result.inserted_id)
    return AuthResponse(access_token=create_access_token(user_id), user_id=user_id)


@router.post("/login", response_model=AuthResponse)
async def login(payload: LoginRequest):
    db = get_db()
    identifier = payload.email.strip().lower()
    if "@" in identifier and not identifier.startswith("@"):
        user = await db.users.find_one({"email": identifier})
    else:
        handle = normalize_username(identifier)
        user = await db.users.find_one(
            {"$or": [{"username": handle}, {"email": identifier}]}
        )

    if not user or not verify_password(payload.password, user["password_hash"]):
        raise HTTPException(status_code=401, detail="Invalid email/username or password")

    user_id = str(user["_id"])
    return AuthResponse(access_token=create_access_token(user_id), user_id=user_id)


@router.post("/change-password")
async def change_password(
    payload: ChangePasswordRequest,
    user_id: str = Depends(get_current_user_id),
):
    from bson import ObjectId

    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if not verify_password(payload.current_password, user["password_hash"]):
        raise HTTPException(status_code=400, detail="Current password is incorrect")

    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"password_hash": hash_password(payload.new_password)}},
    )
    return {"status": "password_updated"}
