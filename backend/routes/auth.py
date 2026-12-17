from datetime import timedelta
import random

from fastapi import APIRouter, Depends, HTTPException, status
from pymongo.errors import DuplicateKeyError

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        AuthResponse,
        ChangePasswordRequest,
        ForgotPasswordRequest,
        LoginRequest,
        RegisterRequest,
        ResetPasswordRequest,
        normalize_username,
        now_utc,
        validate_username,
    )
    from ..security import create_access_token, hash_password, verify_password
    from .user import get_current_user_id
else:
    from database.connection import get_db
    from database.models import (
        AuthResponse,
        ChangePasswordRequest,
        ForgotPasswordRequest,
        LoginRequest,
        RegisterRequest,
        ResetPasswordRequest,
        normalize_username,
        now_utc,
        validate_username,
    )
    from security import create_access_token, hash_password, verify_password
    from routes.user import get_current_user_id

router = APIRouter(prefix="/api/auth", tags=["auth"])


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterRequest):
    if not payload.age_confirmed:
        raise HTTPException(
            status_code=400,
            detail="You must confirm you are 18 years or older to join Vynk.",
        )
    if not payload.terms_accepted:
        raise HTTPException(
            status_code=400,
            detail="Please accept the Terms of Service and Privacy Policy to continue.",
        )

    db = get_db()
    ts = now_utc().isoformat()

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
        "age_18_confirmed": True,
        "terms_accepted_at": ts,
        "privacy_accepted_at": ts,
        "legal_version": payload.legal_version.strip() or "2026-01",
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


@router.post("/forgot-password")
async def forgot_password(payload: ForgotPasswordRequest):
    db = get_db()
    identifier = payload.email.strip().lower()
    handle = normalize_username(identifier)
    user = await db.users.find_one(
        {"$or": [{"email": identifier}, {"username": handle}]}
    )
    if not user:
        return {"status": "sent", "message": "If an account exists, a reset code was issued."}

    code = f"{random.randint(100000, 999999)}"
    expires_at = (now_utc() + timedelta(minutes=15)).isoformat()
    await db.password_resets.delete_many({"user_id": str(user["_id"])})
    await db.password_resets.insert_one(
        {
            "user_id": str(user["_id"]),
            "email": user.get("email"),
            "code_hash": hash_password(code),
            "expires_at": expires_at,
        }
    )
    return {
        "status": "sent",
        "message": "Use your 6-digit recovery code to reset your password.",
        "dev_code": code,
    }


@router.post("/reset-password")
async def reset_password(payload: ResetPasswordRequest):
    from bson import ObjectId

    db = get_db()
    identifier = payload.email.strip().lower()
    handle = normalize_username(identifier)
    user = await db.users.find_one(
        {"$or": [{"email": identifier}, {"username": handle}]}
    )
    if not user:
        raise HTTPException(status_code=400, detail="Invalid recovery request")

    uid = str(user["_id"])
    rec = await db.password_resets.find_one({"user_id": uid})
    if not rec:
        raise HTTPException(status_code=400, detail="No active reset code found")
    if (rec.get("expires_at") or "") < now_utc().isoformat():
        raise HTTPException(status_code=400, detail="Recovery code expired")
    if not verify_password(payload.code.strip(), rec["code_hash"]):
        raise HTTPException(status_code=400, detail="Invalid recovery code")

    await db.users.update_one(
        {"_id": ObjectId(uid)},
        {"$set": {"password_hash": hash_password(payload.new_password)}},
    )
    await db.password_resets.delete_many({"user_id": uid})
    return {"status": "password_reset"}
