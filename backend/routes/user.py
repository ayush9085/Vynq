import base64
from datetime import timedelta
import math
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
        ChatAudioUploadRequest,
        MBTIResult,
        MatchResult,
        OnboardingRequest,
        PhotoCaptionRequest,
        PhotoReorderRequest,
        PhotoUploadRequest,
        UpdateProfileRequest,
        UserPublic,
        normalize_username,
        now_utc,
        sanitize_dealbreakers,
        sanitize_values_lifestyle,
        serialize_user,
        validate_username,
    )
    from ..security import decode_token
    from ..services.matching import compute_match
    from ..services.mbti_engine import analyze_personality
    from .ws import ws_manager
else:
    from database.connection import get_db
    from database.models import (
        AssessmentQuestion,
        ChatAudioUploadRequest,
        MBTIResult,
        MatchResult,
        OnboardingRequest,
        PhotoCaptionRequest,
        PhotoReorderRequest,
        PhotoUploadRequest,
        UpdateProfileRequest,
        UserPublic,
        normalize_username,
        now_utc,
        sanitize_dealbreakers,
        sanitize_values_lifestyle,
        serialize_user,
        validate_username,
    )
    from security import decode_token
    from services.matching import compute_match
    from services.mbti_engine import analyze_personality
    from routes.ws import ws_manager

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


CITY_COORDS: dict[str, tuple[float, float]] = {
    "bengaluru": (12.9716, 77.5946),
    "bangalore": (12.9716, 77.5946),
    "mumbai": (19.0760, 72.8777),
    "delhi": (28.6139, 77.2090),
    "new delhi": (28.6139, 77.2090),
    "hyderabad": (17.3850, 78.4867),
    "pune": (18.5204, 73.8567),
    "chennai": (13.0827, 80.2707),
    "kolkata": (22.5726, 88.3639),
    "ahmedabad": (23.0225, 72.5714),
    "jaipur": (26.9124, 75.7873),
    "chandigarh": (30.7333, 76.7794),
    "kochi": (9.9312, 76.2673),
    "goa": (15.2993, 74.1240),
    "gurugram": (28.4595, 77.0266),
    "gurgaon": (28.4595, 77.0266),
    "noida": (28.5355, 77.3910),
    "indore": (22.7196, 75.8577),
    "lucknow": (26.8467, 80.9462),
    "london": (51.5072, -0.1276),
    "new york": (40.7128, -74.0060),
    "san francisco": (37.7749, -122.4194),
}


def resolve_coordinates(user_doc: dict) -> tuple[float, float] | None:
    lat = user_doc.get("latitude")
    lon = user_doc.get("longitude")
    if isinstance(lat, (int, float)) and isinstance(lon, (int, float)):
        return float(lat), float(lon)
    for field in ("location_tag", "hometown"):
        raw = (user_doc.get(field) or "").strip().lower()
        if not raw:
            continue
        for city, coords in CITY_COORDS.items():
            if city in raw:
                return coords
    return None


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def build_match_result(
    current_user: dict,
    other_user: dict,
    *,
    message_count: int = 0,
) -> MatchResult:
    me_for_match = dict(current_user)
    if not me_for_match.get("mbti"):
        me_for_match["mbti"] = "ENFP"
    other_for_match = dict(other_user)
    if not other_for_match.get("mbti"):
        other_for_match["mbti"] = "ENFP"

    res = compute_match(me_for_match, other_for_match)
    other_id = str(other_user["_id"])
    uname = other_user.get("username")
    full_name = f"{other_user.get('first_name', '')} {other_user.get('last_name', '')}".strip()
    user_photos = list(other_user.get("photos") or [])
    if not user_photos and other_user.get("photo_version"):
        user_photos = [other_user["photo_version"]]
    saved_set = set(current_user.get("saved_profiles", []))
    blind = bool(other_user.get("blind_mode", False) or current_user.get("blind_mode", False))
    show_online = bool(other_user.get("show_online_status", True))
    show_mbti = bool(other_user.get("show_mbti", True))
    my_coords = resolve_coordinates(current_user)
    other_coords = resolve_coordinates(other_user)
    distance_km = (
        round(haversine_km(my_coords[0], my_coords[1], other_coords[0], other_coords[1]), 1)
        if my_coords and other_coords
        else None
    )

    return MatchResult(
        match_user_id=other_id,
        name=full_name or (uname or "Vynk Member"),
        username=uname,
        age=other_user.get("age"),
        mbti=(other_user.get("mbti") or "----") if show_mbti else "----",
        compatibility_score=res["compatibility_score"],
        shared_interests=res["shared_interests"],
        explanation=res["explanation"],
        reasons=res["reasons"],
        connection_insights=res.get("connection_insights") or res["reasons"],
        bio=other_user.get("bio"),
        photo_version=other_user.get("photo_version")
        or (user_photos[0] if user_photos else None),
        photos=user_photos,
        mood_tag=other_user.get("mood_tag"),
        anthem=other_user.get("anthem"),
        location_tag=other_user.get("location_tag"),
        distance_km=distance_km,
        prompts=list(other_user.get("prompts") or []),
        blind_mode=blind,
        message_count=message_count,
        is_online=ws_manager.is_online(other_id) if show_online else False,
        last_active_at=other_user.get("last_active_at") if show_online else None,
        is_saved=other_id in saved_set,
        is_verified=bool(other_user.get("is_verified", False)),
        allow_voice_calls=bool(other_user.get("allow_voice_calls", True)),
        allow_video_calls=bool(other_user.get("allow_video_calls", True)),
        intent=other_user.get("intent"),
        work=other_user.get("work"),
        hometown=other_user.get("hometown"),
        height_cm=other_user.get("height_cm"),
        languages=list(other_user.get("languages") or []),
        voice_bio_id=other_user.get("voice_bio_id"),
        photo_captions=dict(other_user.get("photo_captions") or {}),
        values_lifestyle=sanitize_values_lifestyle(other_user.get("values_lifestyle")),
    )


@router.get("/me", response_model=UserPublic)
async def my_profile(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    ts = now_utc().isoformat()
    user = await db.users.find_one_and_update(
        {"_id": ObjectId(user_id)},
        {"$set": {"last_active_at": ts}},
        return_document=True,
    )
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return UserPublic(**serialize_user(user))


@router.post("/me/boost")
async def boost_my_profile(user_id: str = Depends(get_current_user_id)):
    """Elevate user in Discover results for 30 minutes."""
    db = get_db()
    until = (now_utc() + timedelta(minutes=30)).isoformat()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"boosted_until": until}},
    )
    return {"boosted_until": until}


@router.delete("/me")
async def delete_my_account(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    if ObjectId.is_valid(user_id):
        await db.users.delete_one({"_id": ObjectId(user_id)})
    await db.profile_photos.delete_many({"user_id": user_id})
    await db.chat_images.delete_many({"user_id": user_id})
    await db.chat_audio.delete_many({"user_id": user_id})
    await db.messages.delete_many({"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]})
    await db.swipe_actions.delete_many({"$or": [{"user_id": user_id}, {"target_user_id": user_id}]})
    await db.notifications.delete_many({"$or": [{"user_id": user_id}, {"actor_id": user_id}]})
    await db.matches.delete_many({"users": user_id})
    await db.password_resets.delete_many({"user_id": user_id})
    await db.chat_settings.delete_many({"pair": user_id})
    await db.reports.delete_many(
        {"$or": [{"reporter_id": user_id}, {"reported_user_id": user_id}]}
    )
    await db.date_plans.delete_many({"match_pair": user_id})
    await db.post_date_feedback.delete_many({"user_id": user_id})
    await db.analytics_events.delete_many({"user_id": user_id})
    await db.feedback.delete_many({"user_id": user_id})
    await db.device_push_tokens.delete_many({"user_id": user_id})
    await db.call_sessions.delete_many(
        {"$or": [{"caller_id": user_id}, {"recipient_id": user_id}]}
    )
    await db.users.update_many(
        {"$or": [{"saved_profiles": user_id}, {"blocked_users": user_id}]},
        {"$pull": {"saved_profiles": user_id, "blocked_users": user_id}},
    )
    return {"status": "account_deleted"}


@router.post("/me/consent")
async def update_legal_consent(
    body: dict,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    ts = now_utc().isoformat()
    legal_version = str(body.get("legal_version") or "2026-01")[:32]
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {
            "$set": {
                "terms_accepted_at": ts,
                "privacy_accepted_at": ts,
                "age_18_confirmed": True,
                "legal_version": legal_version,
            }
        },
    )
    return {"status": "recorded", "legal_version": legal_version, "accepted_at": ts}


@router.get("/me/export")
async def export_my_data(user_id: str = Depends(get_current_user_id)):
    """Export all personal data held for the authenticated user (GDPR / DPDP portability)."""
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    profile = serialize_user(user)
    profile["email"] = user.get("email")
    profile["terms_accepted_at"] = user.get("terms_accepted_at")
    profile["privacy_accepted_at"] = user.get("privacy_accepted_at")
    profile["legal_version"] = user.get("legal_version")
    profile["age_18_confirmed"] = bool(user.get("age_18_confirmed", True))

    swipes = await db.swipe_actions.find({"user_id": user_id}).sort("_id", -1).to_list(length=500)
    messages = await db.messages.find(
        {"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]}
    ).sort("_id", -1).to_list(length=500)
    notifs = await db.notifications.find({"user_id": user_id}).sort("_id", -1).to_list(length=200)

    return {
        "exported_at": now_utc().isoformat(),
        "account": profile,
        "assessment_responses": dict(user.get("responses") or {}),
        "swipes": [
            {
                "target_user_id": s.get("target_user_id"),
                "action": s.get("action"),
                "timestamp": s.get("timestamp"),
            }
            for s in swipes
        ],
        "messages": [
            {
                "sender_id": m.get("sender_id"),
                "receiver_id": m.get("receiver_id"),
                "content": m.get("content", ""),
                "timestamp": m.get("timestamp"),
            }
            for m in messages
        ],
        "notifications_count": len(notifs),
    }


@router.post("/me/verify", response_model=UserPublic)
async def verify_my_profile(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if not user.get("photo_version") and not user.get("photos"):
        raise HTTPException(
            status_code=400,
            detail="Upload at least one real profile photo before verifying",
        )
    updated = await db.users.find_one_and_update(
        {"_id": ObjectId(user_id)},
        {"$set": {"is_verified": True}},
        return_document=True,
    )
    return UserPublic(**serialize_user(updated))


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

    if payload.mood_tag is not None:
        updates["mood_tag"] = payload.mood_tag.strip()

    if payload.anthem is not None:
        updates["anthem"] = payload.anthem.strip()

    if payload.location_tag is not None:
        cleaned_loc = payload.location_tag.strip()
        updates["location_tag"] = cleaned_loc
        if payload.latitude is None and payload.longitude is None:
            matched_coords = resolve_coordinates({"location_tag": cleaned_loc})
            if matched_coords:
                updates["latitude"] = matched_coords[0]
                updates["longitude"] = matched_coords[1]

    if payload.latitude is not None:
        updates["latitude"] = payload.latitude

    if payload.longitude is not None:
        updates["longitude"] = payload.longitude

    if payload.max_distance_km is not None:
        updates["max_distance_km"] = payload.max_distance_km

    if payload.prompts is not None:
        cleaned_prompts = []
        for item in payload.prompts[:3]:
            q = (item.get("question") or "").strip()
            a = (item.get("answer") or "").strip()
            if q and a:
                cleaned_prompts.append({"question": q[:120], "answer": a[:240]})
        updates["prompts"] = cleaned_prompts

    if payload.blind_mode is not None:
        updates["blind_mode"] = payload.blind_mode

    if payload.is_paused is not None:
        updates["is_paused"] = payload.is_paused

    if payload.allow_voice_calls is not None:
        updates["allow_voice_calls"] = payload.allow_voice_calls

    if payload.allow_video_calls is not None:
        updates["allow_video_calls"] = payload.allow_video_calls

    if payload.intent is not None:
        updates["intent"] = payload.intent.strip()

    if payload.work is not None:
        updates["work"] = payload.work.strip()

    if payload.hometown is not None:
        updates["hometown"] = payload.hometown.strip()

    if payload.height_cm is not None:
        updates["height_cm"] = payload.height_cm

    if payload.languages is not None:
        updates["languages"] = [l.strip() for l in payload.languages if l.strip()][:8]

    if payload.show_online_status is not None:
        updates["show_online_status"] = payload.show_online_status

    if payload.send_read_receipts is not None:
        updates["send_read_receipts"] = payload.send_read_receipts

    if payload.show_mbti is not None:
        updates["show_mbti"] = payload.show_mbti

    if payload.hidden_usernames is not None:
        updates["hidden_usernames"] = [
            h.strip().lstrip("@").lower() for h in payload.hidden_usernames if h.strip()
        ][:30]

    if payload.values_lifestyle is not None:
        updates["values_lifestyle"] = sanitize_values_lifestyle(payload.values_lifestyle)

    if payload.dealbreakers is not None:
        updates["dealbreakers"] = sanitize_dealbreakers(payload.dealbreakers)

    if payload.tour_state is not None:
        existing_doc = await db.users.find_one({"_id": ObjectId(user_id)}, {"tour_state": 1})
        merged_tour = dict((existing_doc or {}).get("tour_state") or {})
        for k, v in payload.tour_state.items():
            merged_tour[str(k)[:48]] = bool(v)
        updates["tour_state"] = merged_tour

    if payload.notif_messages is not None:
        updates["notif_messages"] = payload.notif_messages

    if payload.notif_matches_likes is not None:
        updates["notif_matches_likes"] = payload.notif_matches_likes

    if payload.notif_calls is not None:
        updates["notif_calls"] = payload.notif_calls

    if payload.notif_dates is not None:
        updates["notif_dates"] = payload.notif_dates

    if payload.notif_show_preview is not None:
        updates["notif_show_preview"] = payload.notif_show_preview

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


@router.post("/me/photos/reorder")
async def reorder_my_photos(
    payload: PhotoReorderRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    current_photos = list(user.get("photos") or [])
    current_set = set(current_photos)
    reordered = [pid for pid in payload.photo_ids if pid in current_set]
    for pid in current_photos:
        if pid not in reordered:
            reordered.append(pid)
    if not reordered:
        return {"photo_version": user.get("photo_version"), "photos": current_photos}
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"photos": reordered, "photo_version": reordered[0]}},
    )
    return {"photo_version": reordered[0], "photos": reordered}


@router.patch("/me/photo-caption")
async def update_photo_caption(
    payload: PhotoCaptionRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {f"photo_captions.{payload.photo_id}": payload.caption.strip()}},
    )
    return {"photo_id": payload.photo_id, "caption": payload.caption.strip()}


@router.post("/me/verify-selfie", response_model=UserPublic)
async def verify_with_selfie(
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
        raise HTTPException(status_code=400, detail="Invalid selfie image")
    if len(image_bytes) < 64 or len(image_bytes) > 2_000_000:
        raise HTTPException(status_code=400, detail="Selfie image size invalid")
    detected_ct = _detect_image_content_type(image_bytes, content_type.lower())
    if not detected_ct:
        raise HTTPException(status_code=400, detail="Unsupported selfie format")

    db = get_db()
    updated = await db.users.find_one_and_update(
        {"_id": ObjectId(user_id)},
        {"$set": {"is_verified": True, "selfie_verified_at": now_utc().isoformat()}},
        return_document=True,
    )
    if not updated:
        raise HTTPException(status_code=404, detail="User not found")
    return UserPublic(**serialize_user(updated))


@router.post("/me/voice-bio")
async def upload_voice_bio(
    payload: ChatAudioUploadRequest,
    user_id: str = Depends(get_current_user_id),
):
    raw_b64 = payload.audio_base64.strip()
    content_type = payload.content_type.strip().lower()
    if raw_b64.startswith("data:") and ";base64," in raw_b64:
        header, raw_b64 = raw_b64.split(";base64,", 1)
        content_type = header.replace("data:", "").strip().lower() or content_type
    try:
        audio_bytes = base64.b64decode(raw_b64, validate=True)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid audio data")
    if len(audio_bytes) < 32 or len(audio_bytes) > 2_000_000:
        raise HTTPException(status_code=400, detail="Voice bio must be under 2 MB")

    db = get_db()
    audio_id = f"vbio_{int(time.time() * 1000)}_{uuid.uuid4().hex[:6]}"
    await db.chat_audio.insert_one(
        {
            "audio_id": audio_id,
            "user_id": user_id,
            "content_type": content_type,
            "duration_ms": int(payload.duration_ms),
            "data": Binary(audio_bytes),
            "created_at": now_utc().isoformat(),
        }
    )
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$set": {"voice_bio_id": audio_id}},
    )
    return {"voice_bio_id": audio_id}


@router.delete("/me/voice-bio")
async def delete_voice_bio(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    user = await db.users.find_one({"_id": ObjectId(user_id)}, {"voice_bio_id": 1})
    old_vid = (user or {}).get("voice_bio_id")
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$unset": {"voice_bio_id": ""}},
    )
    if old_vid:
        await db.chat_audio.delete_many({"audio_id": old_vid, "user_id": user_id})
    return {"status": "deleted"}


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
    scored_results: list[tuple[int, float, MatchResult]] = []
    for u in candidates:
        uid = str(u["_id"])
        if uid in blocked_ids or user_id in set(u.get("blocked_users") or []):
            continue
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

        built = build_match_result(current_user, u)
        scored_results.append((rank, -built.compatibility_score, built))

    scored_results.sort(key=lambda item: (item[0], item[1]))
    return [item[2] for item in scored_results[:limit]]


@router.get("/by-username/{username}", response_model=MatchResult)
async def get_user_by_username(
    username: str,
    user_id: str = Depends(get_current_user_id),
):
    clean = normalize_username(username)
    if not clean:
        raise HTTPException(status_code=404, detail="User not found")
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    other_user = await db.users.find_one({"username": clean})
    if not current_user or not other_user:
        raise HTTPException(status_code=404, detail="User not found")
    other_id = str(other_user["_id"])
    if other_id in set(current_user.get("blocked_users") or []) or user_id in set(
        other_user.get("blocked_users") or []
    ):
        raise HTTPException(status_code=404, detail="User not found")
    msg_count = await db.messages.count_documents(
        {
            "$or": [
                {"sender_id": user_id, "receiver_id": str(other_user["_id"])},
                {"sender_id": str(other_user["_id"]), "receiver_id": user_id},
            ]
        }
    )
    return build_match_result(current_user, other_user, message_count=msg_count)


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
