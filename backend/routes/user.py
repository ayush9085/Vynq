import base64
import re
import time
import uuid

from bson import Binary, ObjectId
from fastapi import APIRouter, Depends, Header, HTTPException, Query, Response, status
from pymongo.errors import DuplicateKeyError

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        AssessmentQuestion,
        MBTIResult,
        MatchResult,
        OnboardingRequest,
        PhotoUploadRequest,
        UpdateProfileRequest,
        UserPublic,
        now_utc,
        serialize_user,
        validate_username,
    )
    from ..security import decode_token
    from ..services.matching import compute_match
    from ..services.mbti_engine import analyze_personality
else:
    from database.connection import get_db
    from database.models import (
        AssessmentQuestion,
        MBTIResult,
        MatchResult,
        OnboardingRequest,
        PhotoUploadRequest,
        UpdateProfileRequest,
        UserPublic,
        now_utc,
        serialize_user,
        validate_username,
    )
    from security import decode_token
    from services.matching import compute_match
    from services.mbti_engine import analyze_personality

router = APIRouter(prefix="/api/users", tags=["users"])

QUESTIONS = [
    AssessmentQuestion(id=1, text="Describe your ideal weekend."),
    AssessmentQuestion(id=2, text="How do you make decisions under pressure?"),
    AssessmentQuestion(id=3, text="What kind of people energize you most?"),
    AssessmentQuestion(id=4, text="How do you usually plan your week?"),
    AssessmentQuestion(id=5, text="Do you prefer working in teams or independently? Why?"),
    AssessmentQuestion(id=6, text="How do you handle conflict or disagreements?"),
    AssessmentQuestion(id=7, text="What motivates you — logic and strategy, or values and emotions?"),
    AssessmentQuestion(id=8, text="Do you prefer a structured routine or a flexible, spontaneous lifestyle?"),
]


def get_current_user_id(authorization: str | None = Header(default=None)) -> str:
    if not authorization:
        raise HTTPException(status_code=401, detail="Missing authorization token")

    parts = authorization.split(" ", 1)
    if len(parts) != 2 or parts[0].lower() != "bearer":
        raise HTTPException(status_code=401, detail="Invalid authorization header")

    payload = decode_token(parts[1])
    if not payload or "user_id" not in payload:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

    return str(payload["user_id"])


@router.get("/assessment-questions", response_model=list[AssessmentQuestion])
async def assessment_questions():
    return QUESTIONS


@router.post("/onboarding", response_model=MBTIResult)
async def onboarding(payload: OnboardingRequest, user_id: str = Depends(get_current_user_id)):
    db = get_db()

    analysis = analyze_personality(payload.responses)

    update = {
        "$set": {
            "age": payload.age,
            "gender": payload.gender,
            "interests": payload.interests,
            "responses": payload.responses,
            "mbti": analysis["mbti"],
            "mbti_confidence": analysis["confidence"],
            "keyword_counts": analysis["keyword_counts"],
            "axis_scores": analysis["axis_scores"],
        }
    }

    result = await db.users.update_one({"_id": ObjectId(user_id)}, update)
    if result.matched_count == 0:
        raise HTTPException(status_code=404, detail="User not found")

    return MBTIResult(
        mbti=analysis["mbti"],
        confidence=analysis["confidence"],
        keyword_counts=analysis["keyword_counts"],
        axis_scores=analysis["axis_scores"],
        type_description=analysis["type_description"],
        total_keywords_detected=analysis["total_keywords_detected"],
        tokens_analyzed=analysis["tokens_analyzed"],
        message=f"AI Personality Analysis Complete: You are {analysis['mbti']} — {analysis['type_description']}",
    )


@router.get("/me", response_model=UserPublic)
async def my_profile(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return UserPublic(**serialize_user(user))


@router.get("/check-username/{username}")
async def check_username(
    username: str,
    authorization: str | None = Header(default=None),
):
    ok, clean, err = validate_username(username)
    if not ok or not clean:
        return {
            "username": clean or "",
            "valid": False,
            "available": False,
            "reason": err or "Invalid username",
        }

    current_user_id: str | None = None
    if authorization:
        try:
            current_user_id = get_current_user_id(authorization)
        except HTTPException:
            current_user_id = None

    db = get_db()
    query: dict = {"username": clean}
    if current_user_id and ObjectId.is_valid(current_user_id):
        query["_id"] = {"$ne": ObjectId(current_user_id)}

    taken = await db.users.find_one(query, {"_id": 1})
    return {
        "username": clean,
        "valid": True,
        "available": taken is None,
        "reason": "Username already taken" if taken else None,
    }


@router.patch("/me", response_model=UserPublic)
async def update_my_profile(
    payload: UpdateProfileRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    updates: dict = {}

    if payload.first_name is not None:
        cleaned = payload.first_name.strip()
        if not cleaned:
            raise HTTPException(status_code=400, detail="First name cannot be empty")
        updates["first_name"] = cleaned

    if payload.last_name is not None:
        cleaned = payload.last_name.strip()
        if not cleaned:
            raise HTTPException(status_code=400, detail="Last name cannot be empty")
        updates["last_name"] = cleaned

    if payload.username is not None:
        ok, clean_username, err = validate_username(payload.username)
        if not ok or not clean_username:
            raise HTTPException(status_code=400, detail=err or "Invalid username")
        taken = await db.users.find_one(
            {"username": clean_username, "_id": {"$ne": ObjectId(user_id)}},
            {"_id": 1},
        )
        if taken:
            raise HTTPException(status_code=409, detail="Username already taken")
        updates["username"] = clean_username

    if payload.age is not None:
        updates["age"] = payload.age

    if payload.gender is not None:
        updates["gender"] = payload.gender.strip()

    if payload.bio is not None:
        updates["bio"] = payload.bio.strip()

    if payload.interests is not None:
        updates["interests"] = [i.strip() for i in payload.interests if i.strip()]

    if payload.preferred_gender is not None:
        updates["preferred_gender"] = payload.preferred_gender.strip()

    if payload.min_age is not None:
        updates["min_age"] = payload.min_age

    if payload.max_age is not None:
        updates["max_age"] = payload.max_age

    if payload.only_real_photos is not None:
        updates["only_real_photos"] = payload.only_real_photos

    if updates:
        try:
            res = await db.users.update_one(
                {"_id": ObjectId(user_id)},
                {"$set": updates},
            )
            if res.matched_count == 0:
                raise HTTPException(status_code=404, detail="User not found")
        except DuplicateKeyError:
            raise HTTPException(status_code=409, detail="Username already taken")

    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return UserPublic(**serialize_user(user))


def _detect_image_content_type(raw: bytes, declared: str) -> str | None:
    if raw.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if raw.startswith(b"RIFF") and raw[8:12] == b"WEBP":
        return "image/webp"
    if raw.startswith(b"GIF87a") or raw.startswith(b"GIF89a"):
        return "image/gif"
    if declared in ("image/jpeg", "image/jpg", "image/png", "image/webp"):
        return declared
    return None


@router.post("/me/photo")
async def upload_my_photo(
    payload: PhotoUploadRequest,
    user_id: str = Depends(get_current_user_id),
):
    raw_b64 = payload.image_base64.strip()
    content_type = payload.content_type
    if raw_b64.startswith("data:") and ";base64," in raw_b64:
        header, raw_b64 = raw_b64.split(";base64,", 1)
        content_type = header.replace("data:", "") or content_type

    try:
        image_bytes = base64.b64decode(raw_b64, validate=True)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid base64 image data")

    if len(image_bytes) < 64:
        raise HTTPException(status_code=400, detail="Image is too small or empty")
    if len(image_bytes) > 1_500_000:
        raise HTTPException(
            status_code=413,
            detail="Image must be under 1.5 MB after compression",
        )

    detected_ct = _detect_image_content_type(image_bytes, content_type.lower())
    if not detected_ct:
        raise HTTPException(
            status_code=400,
            detail="Unsupported image format (use JPEG, PNG, or WebP)",
        )

    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    existing_photos = list(user.get("photos") or [])
    if not existing_photos and user.get("photo_version"):
        # Migrate legacy single photo into photo_id keyed entry if needed
        existing_photos = [user["photo_version"]]
        await db.profile_photos.update_one(
            {"user_id": user_id, "photo_id": {"$exists": False}},
            {"$set": {"photo_id": user["photo_version"]}},
        )

    if len(existing_photos) >= 6:
        raise HTTPException(
            status_code=400,
            detail="Maximum 6 profile photos allowed. Delete one first.",
        )

    photo_id = f"{int(time.time() * 1000)}_{uuid.uuid4().hex[:6]}"
    await db.profile_photos.insert_one(
        {
            "photo_id": photo_id,
            "user_id": user_id,
            "content_type": detected_ct,
            "data": Binary(image_bytes),
            "updated_at": now_utc().isoformat(),
        }
    )

    if payload.set_primary or not existing_photos:
        new_photos = [photo_id, *existing_photos]
    else:
        new_photos = [*existing_photos, photo_id]

    primary = new_photos[0]
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"photos": new_photos, "photo_version": primary}},
    )

    return {
        "photo_id": photo_id,
        "photo_version": primary,
        "photos": new_photos,
        "content_type": detected_ct,
    }


@router.patch("/me/photos/primary/{photo_id}")
async def set_primary_photo(
    photo_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    photos = list(user.get("photos") or [])
    if photo_id not in photos:
        raise HTTPException(status_code=404, detail="Photo not found")
    new_photos = [photo_id, *[p for p in photos if p != photo_id]]
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"photos": new_photos, "photo_version": photo_id}},
    )
    return {"photo_version": photo_id, "photos": new_photos}


@router.delete("/me/photo/{photo_id}")
async def delete_specific_photo(
    photo_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    photos = list(user.get("photos") or [])
    if not photos and user.get("photo_version") == photo_id:
        photos = [photo_id]

    remaining = [p for p in photos if p != photo_id]
    await db.profile_photos.delete_one({"user_id": user_id, "photo_id": photo_id})

    if remaining:
        await db.users.update_one(
            {"_id": ObjectId(user_id)},
            {"$set": {"photos": remaining, "photo_version": remaining[0]}},
        )
        return {"status": "deleted", "photo_version": remaining[0], "photos": remaining}

    await db.profile_photos.delete_many({"user_id": user_id})
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$unset": {"photo_version": ""}, "$set": {"photos": []}},
    )
    return {"status": "deleted", "photo_version": None, "photos": []}


@router.delete("/me/photo")
async def delete_my_photo(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    await db.profile_photos.delete_many({"user_id": user_id})
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$unset": {"photo_version": ""}, "$set": {"photos": []}},
    )
    return {"status": "deleted", "photo_version": None, "photos": []}


@router.get("/search", response_model=list[MatchResult])
async def search_users(
    q: str = Query(min_length=1, max_length=60),
    limit: int = Query(default=25, ge=1, le=50),
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not current_user:
        raise HTTPException(status_code=404, detail="User not found")

    cleaned = q.strip()
    handle_query = cleaned.lstrip("@")
    if not handle_query:
        return []

    escaped = re.escape(handle_query)
    tokens = [re.escape(part) for part in handle_query.split() if part]
    blocked_ids = set(current_user.get("blocked_users", []))

    or_clauses: list[dict] = [
        {"username": {"$regex": escaped, "$options": "i"}},
        {"first_name": {"$regex": escaped, "$options": "i"}},
        {"last_name": {"$regex": escaped, "$options": "i"}},
    ]
    if len(tokens) >= 2:
        or_clauses.append(
            {
                "$and": [
                    {"first_name": {"$regex": tokens[0], "$options": "i"}},
                    {"last_name": {"$regex": tokens[-1], "$options": "i"}},
                ]
            }
        )

    cursor = db.users.find(
        {
            "_id": {"$ne": ObjectId(user_id)},
            "$or": or_clauses,
        }
    ).limit(100)
    candidates = await cursor.to_list(length=100)

    q_lower = handle_query.lower()
    me_for_match = dict(current_user)
    if not me_for_match.get("mbti"):
        me_for_match["mbti"] = "ENFP"

    scored_results: list[tuple[int, float, MatchResult]] = []
    for u in candidates:
        uid = str(u["_id"])
        if uid in blocked_ids:
            continue
        other_for_match = dict(u)
        if not other_for_match.get("mbti"):
            other_for_match["mbti"] = "ENFP"

        res = compute_match(me_for_match, other_for_match)
        uname = (u.get("username") or "").lower()
        full_name = f"{u.get('first_name', '')} {u.get('last_name', '')}".strip()

        if uname == q_lower:
            rank = 0
        elif uname.startswith(q_lower):
            rank = 1
        elif full_name.lower().startswith(q_lower):
            rank = 2
        else:
            rank = 3

        user_photos = list(u.get("photos") or [])
        if not user_photos and u.get("photo_version"):
            user_photos = [u["photo_version"]]

        scored_results.append(
            (
                rank,
                -res["compatibility_score"],
                MatchResult(
                    match_user_id=uid,
                    name=full_name or (uname or "Vynk Member"),
                    username=u.get("username"),
                    age=u.get("age"),
                    mbti=u.get("mbti") or "----",
                    compatibility_score=res["compatibility_score"],
                    shared_interests=res["shared_interests"],
                    explanation=res["explanation"],
                    reasons=res["reasons"],
                    bio=u.get("bio"),
                    photo_version=u.get("photo_version") or (user_photos[0] if user_photos else None),
                    photos=user_photos,
                ),
            )
        )

    scored_results.sort(key=lambda item: (item[0], item[1]))
    return [item[2] for item in scored_results[:limit]]


@router.get("/{target_user_id}/photo")
async def get_user_photo(
    target_user_id: str,
    p: str | None = Query(default=None),
    v: str | None = Query(default=None),
):
    if not ObjectId.is_valid(target_user_id):
        raise HTTPException(status_code=404, detail="Photo not found")
    db = get_db()
    requested_id = p or v
    photo = None
    if requested_id:
        photo = await db.profile_photos.find_one(
            {"user_id": target_user_id, "photo_id": requested_id}
        )
    if not photo:
        photo = await db.profile_photos.find_one(
            {"user_id": target_user_id},
            sort=[("_id", -1)],
        )
    if not photo or not photo.get("data"):
        raise HTTPException(status_code=404, detail="Photo not found")

    return Response(
        content=bytes(photo["data"]),
        media_type=photo.get("content_type", "image/jpeg"),
        headers={"Cache-Control": "public, max-age=86400"},
    )
