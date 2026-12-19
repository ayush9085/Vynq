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
    terms_accepted: bool = True
    age_confirmed: bool = True
    legal_version: str = Field(default="2026-01", max_length=32)


class LegalConsentRequest(BaseModel):
    terms_accepted: bool = True
    privacy_accepted: bool = True
    age_confirmed: bool = True
    legal_version: str = Field(default="2026-01", max_length=32)


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=120)
    password: str


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str = Field(min_length=6, max_length=128)


class ForgotPasswordRequest(BaseModel):
    email: str = Field(min_length=3, max_length=120)


class ResetPasswordRequest(BaseModel):
    email: str = Field(min_length=3, max_length=120)
    code: str = Field(min_length=4, max_length=12)
    new_password: str = Field(min_length=6, max_length=128)


class PhotoReorderRequest(BaseModel):
    photo_ids: list[str] = Field(min_length=1, max_length=6)


class PhotoCaptionRequest(BaseModel):
    photo_id: str = Field(min_length=1, max_length=100)
    caption: str = Field(default="", max_length=120)


class ComplimentRequest(BaseModel):
    target_user_id: str
    target_type: str = Field(default="prompt", pattern="^(photo|prompt)$")
    target_label: str = Field(default="", max_length=120)
    comment: str = Field(min_length=1, max_length=400)


class FeedbackRequest(BaseModel):
    category: str = Field(default="feedback", max_length=40)
    message: str = Field(min_length=3, max_length=1500)


class DisappearSettingsRequest(BaseModel):
    hours: int = Field(ge=0, le=720)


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
    mood_tag: str | None = Field(default=None, max_length=60)
    anthem: str | None = Field(default=None, max_length=100)
    location_tag: str | None = Field(default=None, max_length=60)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    max_distance_km: int | None = Field(default=None, ge=5, le=2000)
    prompts: list[dict[str, str]] | None = None
    blind_mode: bool | None = None
    is_paused: bool | None = None
    allow_voice_calls: bool | None = None
    allow_video_calls: bool | None = None
    intent: str | None = Field(default=None, max_length=60)
    work: str | None = Field(default=None, max_length=80)
    hometown: str | None = Field(default=None, max_length=80)
    height_cm: int | None = Field(default=None, ge=120, le=230)
    languages: list[str] | None = None
    show_online_status: bool | None = None
    send_read_receipts: bool | None = None
    show_mbti: bool | None = None
    hidden_usernames: list[str] | None = None


class PhotoUploadRequest(BaseModel):
    image_base64: str = Field(min_length=16, max_length=3_000_000)
    content_type: str = Field(default="image/jpeg", max_length=40)
    set_primary: bool = False


class ChatAudioUploadRequest(BaseModel):
    audio_base64: str = Field(min_length=16, max_length=4_500_000)
    content_type: str = Field(default="audio/m4a", max_length=60)
    duration_ms: int = Field(default=0, ge=0, le=300_000)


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
    mood_tag: str | None = None
    anthem: str | None = None
    location_tag: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    max_distance_km: int = 100
    prompts: list[dict[str, str]] = Field(default_factory=list)
    blind_mode: bool = False
    is_paused: bool = False
    is_verified: bool = False
    last_active_at: str | None = None
    allow_voice_calls: bool = True
    allow_video_calls: bool = True
    intent: str | None = None
    work: str | None = None
    hometown: str | None = None
    height_cm: int | None = None
    languages: list[str] = Field(default_factory=list)
    voice_bio_id: str | None = None
    photo_captions: dict[str, str] = Field(default_factory=dict)
    show_online_status: bool = True
    send_read_receipts: bool = True
    show_mbti: bool = True
    hidden_usernames: list[str] = Field(default_factory=list)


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
    mood_tag: str | None = None
    anthem: str | None = None
    location_tag: str | None = None
    distance_km: float | None = None
    prompts: list[dict[str, str]] = Field(default_factory=list)
    blind_mode: bool = False
    message_count: int = 0
    is_online: bool = False
    last_active_at: str | None = None
    is_saved: bool = False
    is_verified: bool = False
    allow_voice_calls: bool = True
    allow_video_calls: bool = True
    intent: str | None = None
    work: str | None = None
    hometown: str | None = None
    height_cm: int | None = None
    languages: list[str] = Field(default_factory=list)
    voice_bio_id: str | None = None
    photo_captions: dict[str, str] = Field(default_factory=dict)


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
    audio_id: str | None = None
    audio_duration_ms: int | None = None
    reply_to_id: str | None = None
    view_once: bool = False
    meta: dict[str, Any] | None = None


class ChatEditRequest(BaseModel):
    content: str = Field(min_length=1, max_length=2000)


class ChatGameVoteRequest(BaseModel):
    choice: str = Field(min_length=1, max_length=240)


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
    audio_id: str | None = None
    audio_duration_ms: int | None = None
    reply_to: dict[str, Any] | None = None
    reactions: list[dict[str, str]] = Field(default_factory=list)
    edited: bool = False
    pinned: bool = False
    view_once: bool = False
    viewed_once: bool = False
    meta: dict[str, Any] | None = None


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
        "mood_tag": doc.get("mood_tag"),
        "anthem": doc.get("anthem"),
        "location_tag": doc.get("location_tag"),
        "latitude": doc.get("latitude"),
        "longitude": doc.get("longitude"),
        "max_distance_km": int(doc.get("max_distance_km", 100) or 100),
        "prompts": list(doc.get("prompts") or []),
        "blind_mode": bool(doc.get("blind_mode", False)),
        "is_paused": bool(doc.get("is_paused", False)),
        "is_verified": bool(doc.get("is_verified", False)),
        "last_active_at": doc.get("last_active_at"),
        "allow_voice_calls": bool(doc.get("allow_voice_calls", True)),
        "allow_video_calls": bool(doc.get("allow_video_calls", True)),
        "intent": doc.get("intent"),
        "work": doc.get("work"),
        "hometown": doc.get("hometown"),
        "height_cm": doc.get("height_cm"),
        "languages": list(doc.get("languages") or []),
        "voice_bio_id": doc.get("voice_bio_id"),
        "photo_captions": dict(doc.get("photo_captions") or {}),
        "show_online_status": bool(doc.get("show_online_status", True)),
        "send_read_receipts": bool(doc.get("send_read_receipts", True)),
        "show_mbti": bool(doc.get("show_mbti", True)),
        "hidden_usernames": list(doc.get("hidden_usernames") or []),
    }
