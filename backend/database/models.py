import re
from datetime import datetime, timezone
from typing import Any

from pydantic import BaseModel, EmailStr, Field

USERNAME_RE = re.compile(r"^[a-z0-9][a-z0-9_.]{2,23}$")


def normalize_username(raw: str | None) -> str | None:
    if raw is None:
        return None
    cleaned = raw.strip().lstrip("@").lower()
    return cleaned or None


def validate_username(raw: str | None) -> tuple[bool, str | None, str | None]:
    cleaned = normalize_username(raw)
    if not cleaned:
        return False, None, "Username is required"
    if len(cleaned) < 3 or len(cleaned) > 24:
        return False, cleaned, "Username must be 3–24 characters"
    if not USERNAME_RE.match(cleaned) or cleaned.endswith(".") or ".." in cleaned or "__" in cleaned:
        return (
            False,
            cleaned,
            "Use lowercase letters, numbers, _ or . (start with letter/number, no .. or __)",
        )
    return True, cleaned, None


class RegisterRequest(BaseModel):
    email: EmailStr
    first_name: str = Field(min_length=1, max_length=60)
    last_name: str = Field(min_length=1, max_length=60)
    username: str | None = Field(default=None, max_length=32)
    password: str = Field(min_length=6, max_length=128)


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=120)
    password: str


class UpdateProfileRequest(BaseModel):
    first_name: str | None = Field(default=None, min_length=1, max_length=60)
    last_name: str | None = Field(default=None, min_length=1, max_length=60)
    username: str | None = Field(default=None, max_length=32)
    age: int | None = Field(default=None, ge=18, le=99)
    gender: str | None = Field(default=None, min_length=1, max_length=40)
    bio: str | None = Field(default=None, max_length=300)
    interests: list[str] | None = None
    preferred_gender: str | None = Field(default=None, max_length=40)
    min_age: int | None = Field(default=None, ge=18, le=99)
    max_age: int | None = Field(default=None, ge=18, le=99)
    only_real_photos: bool | None = None


class PhotoUploadRequest(BaseModel):
    image_base64: str = Field(min_length=16, max_length=3_000_000)
    content_type: str = Field(default="image/jpeg", max_length=40)
    set_primary: bool = False


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user_id: str


class AssessmentQuestion(BaseModel):
    id: int
    text: str


class OnboardingRequest(BaseModel):
    age: int = Field(ge=18, le=99)
    gender: str = Field(min_length=1, max_length=40)
    interests: list[str] = Field(default_factory=list)
    responses: dict[str, str]


class MBTIResult(BaseModel):
    mbti: str
    confidence: float
    keyword_counts: dict[str, int]
    axis_scores: dict[str, dict] = {}
    type_description: str = ""
    total_keywords_detected: int = 0
    tokens_analyzed: int = 0
    message: str


class UserPublic(BaseModel):
    id: str
    first_name: str
    last_name: str
    username: str | None = None
    age: int | None = None
    gender: str | None = None
    bio: str | None = None
    interests: list[str] = Field(default_factory=list)
    mbti: str | None = None
    mbti_confidence: float | None = None
    photo_version: str | None = None
    photos: list[str] = Field(default_factory=list)
    preferred_gender: str | None = None
    min_age: int = 18
    max_age: int = 99
    only_real_photos: bool = False


class MatchResult(BaseModel):
    match_user_id: str
    name: str
    username: str | None = None
    age: int | None = None
    mbti: str
    compatibility_score: float
    shared_interests: list[str]
    explanation: str
    reasons: list[str]
    bio: str | None = None
    photo_version: str | None = None
    photos: list[str] = Field(default_factory=list)


class NotificationEvent(BaseModel):
    id: str
    type: str
    title: str
    body: str
    actor_id: str
    actor_name: str
    actor_username: str | None = None
    actor_mbti: str = ""
    actor_photo_version: str | None = None
    ref_id: str | None = None
    created_at: str
    read: bool = False


class NotificationFeedResponse(BaseModel):
    unread_count: int = 0
    unread_messages_count: int = 0
    unread_likes_count: int = 0
    events: list[NotificationEvent] = Field(default_factory=list)


class MarkNotificationsReadRequest(BaseModel):
    ids: list[str] | None = None
    type: str | None = None
    actor_id: str | None = None


# ── Chat ──

class ChatMessageRequest(BaseModel):
    receiver_id: str
    content: str = Field(default="", max_length=2000)
    image_id: str | None = None
    reply_to_id: str | None = None


class ChatReactionRequest(BaseModel):
    emoji: str = Field(min_length=1, max_length=16)


class ChatMessageResponse(BaseModel):
    id: str
    sender_id: str
    receiver_id: str
    content: str
    timestamp: str
    sender_name: str = ""
    read: bool = False
    image_id: str | None = None
    reply_to: dict[str, Any] | None = None
    reactions: list[dict[str, str]] = Field(default_factory=list)


# ── Icebreakers ──

class IcebreakerResponse(BaseModel):
    icebreakers: list[str]
    context: str = ""


# ── Analytics ──

class SwipeAction(BaseModel):
    target_user_id: str
    action: str = Field(pattern="^(like|pass|super)$")


class SwipeStats(BaseModel):
    total_swipes: int = 0
    likes: int = 0
    passes: int = 0
    super_likes: int = 0
    like_rate: float = 0.0
    top_match_type: str = ""
    avg_compatibility: float = 0.0
    swipe_history: list[dict] = Field(default_factory=list)


# ── Report ──

class ReportRequest(BaseModel):
    reported_user_id: str
    reason: str = Field(min_length=1, max_length=500)


class ReportResponse(BaseModel):
    message: str
    report_id: str


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def serialize_user(doc: dict[str, Any]) -> dict[str, Any]:
    photos = list(doc.get("photos") or [])
    if not photos and doc.get("photo_version"):
        photos = [doc["photo_version"]]
    return {
        "id": str(doc["_id"]),
        "first_name": doc.get("first_name", ""),
        "last_name": doc.get("last_name", ""),
        "username": doc.get("username"),
        "age": doc.get("age"),
        "gender": doc.get("gender"),
        "bio": doc.get("bio"),
        "interests": doc.get("interests", []),
        "mbti": doc.get("mbti"),
        "mbti_confidence": doc.get("mbti_confidence"),
        "photo_version": doc.get("photo_version") or (photos[0] if photos else None),
        "photos": photos,
        "preferred_gender": doc.get("preferred_gender"),
        "min_age": int(doc.get("min_age", 18)),
        "max_age": int(doc.get("max_age", 99)),
        "only_real_photos": bool(doc.get("only_real_photos", False)),
    }
