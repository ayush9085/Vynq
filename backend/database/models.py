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


class AnalyticsEventRequest(BaseModel):
    event_name: str = Field(min_length=2, max_length=64)
    properties: dict[str, Any] = Field(default_factory=dict)


class DatePlacePayload(BaseModel):
    provider_place_id: str = Field(min_length=1, max_length=160)
    place_name: str = Field(min_length=1, max_length=160)
    formatted_address: str = Field(default="", max_length=320)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    maps_url: str = Field(default="", max_length=500)
    provider: str = Field(default="osm", max_length=40)


class DatePlanCreateRequest(BaseModel):
    recipient_id: str
    place: DatePlacePayload
    scheduled_at: str = Field(min_length=10, max_length=64)
    note: str = Field(default="", max_length=300)


class DatePlanRespondRequest(BaseModel):
    action: str = Field(
        pattern="^(accept|decline|propose_reschedule|accept_reschedule|cancel)$"
    )
    scheduled_at: str | None = Field(default=None, max_length=64)
    place: DatePlacePayload | None = None
    note: str | None = Field(default=None, max_length=300)


class DateSafetyShareRequest(BaseModel):
    checkin_after_hours: int = Field(default=3, ge=1, le=24)
    channel: str = Field(default="share_sheet", max_length=40)


class DateSafetyCheckInRequest(BaseModel):
    status: str = Field(pattern="^(good|help)$")


class PostDateFeedbackRequest(BaseModel):
    outcome: str = Field(pattern="^(see_again|good|unsure|not_for_me|skipped)$")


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
    values_lifestyle: dict[str, str] | None = None
    dealbreakers: dict[str, dict[str, Any]] | None = None
    tour_state: dict[str, bool] | None = None
    notif_messages: bool | None = None
    notif_matches_likes: bool | None = None
    notif_calls: bool | None = None
    notif_dates: bool | None = None
    notif_show_preview: bool | None = None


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
    values_lifestyle: dict[str, str] = Field(default_factory=dict)
    dealbreakers: dict[str, dict[str, Any]] = Field(default_factory=dict)
    tour_state: dict[str, bool] = Field(default_factory=dict)
    profile_completion: dict[str, Any] = Field(default_factory=dict)
    notif_messages: bool = True
    notif_matches_likes: bool = True
    notif_calls: bool = True
    notif_dates: bool = True
    notif_show_preview: bool = True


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
    connection_insights: list[str] = Field(default_factory=list)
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
    values_lifestyle: dict[str, str] = Field(default_factory=dict)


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


class DevicePushTokenRegisterRequest(BaseModel):
    device_id: str = Field(min_length=4, max_length=128)
    platform: str = Field(default="android", pattern="^(android|ios|web)$")
    fcm_token: str = Field(min_length=16, max_length=512)


class MuteConversationRequest(BaseModel):
    duration_seconds: int | None = Field(default=None, ge=0, le=31536000)


class CallStartRequest(BaseModel):
    recipient_id: str
    call_type: str = Field(default="voice", pattern="^(voice|video)$")
    call_id: str | None = Field(default=None, max_length=128)


class CallRespondRequest(BaseModel):
    action: str = Field(pattern="^(accept|decline|cancel|end)$")
    reason: str | None = Field(default=None, max_length=64)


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


ALLOWED_VALUES_OPTIONS: dict[str, set[str]] = {
    "texting_freq": {"light", "steady", "frequent"},
    "comms_channel": {"text", "calls", "balanced"},
    "comms_style": {"direct", "gentle", "balanced"},
    "conflict_style": {"talk_now", "cool_off_first", "flexible"},
    "social_energy": {"homebody", "balanced", "social"},
    "planning_style": {"spontaneous", "balanced", "planner"},
    "affection_style": {"private", "balanced", "expressive"},
    "smoking": {"no", "socially", "yes"},
    "drinking": {"no", "socially", "regularly"},
    "fitness": {"active", "moderate", "relaxed"},
    "sleep_schedule": {"early_bird", "flexible", "night_owl"},
    "pets": {"love_pets", "open", "no_pets"},
    "diet": {"veg", "non_veg", "vegan", "flexible"},
    "family_plans": {"want_kids", "open", "dont_want", "prefer_not_to_say"},
    "relationship_pace": {"slow", "natural", "intentional"},
}


def sanitize_values_lifestyle(raw: dict[str, Any] | None) -> dict[str, str]:
    if not isinstance(raw, dict):
        return {}
    cleaned: dict[str, str] = {}
    for k, v in raw.items():
        if k in ALLOWED_VALUES_OPTIONS and isinstance(v, str):
            val = v.strip().lower()
            if val in ALLOWED_VALUES_OPTIONS[k]:
                cleaned[k] = val
    return cleaned


def sanitize_dealbreakers(raw: dict[str, Any] | None) -> dict[str, dict[str, Any]]:
    if not isinstance(raw, dict):
        return {}
    cleaned: dict[str, dict[str, Any]] = {}
    for k, rule in raw.items():
        if k not in ALLOWED_VALUES_OPTIONS and k != "intent":
            continue
        if not isinstance(rule, dict):
            continue
        mode = str(rule.get("mode") or "ignore").strip().lower()
        if mode not in {"ignore", "prefer", "dealbreaker"}:
            mode = "ignore"
        vals_raw = rule.get("values") or []
        vals: list[str] = []
        if isinstance(vals_raw, list):
            for item in vals_raw[:6]:
                s = str(item).strip()
                if s:
                    vals.append(s if k == "intent" else s.lower())
        if mode != "ignore" and vals:
            cleaned[k] = {"mode": mode, "values": vals}
    return cleaned


def compute_profile_completion(doc: dict[str, Any]) -> dict[str, Any]:
    photos = list(doc.get("photos") or [])
    if not photos and doc.get("photo_version"):
        photos = [doc["photo_version"]]
    prompts = [p for p in (doc.get("prompts") or []) if (p.get("answer") or "").strip()]
    interests = [i for i in (doc.get("interests") or []) if str(i).strip()]
    bio = (doc.get("bio") or "").strip()
    intent = (doc.get("intent") or "").strip()
    work = (doc.get("work") or "").strip()
    hometown = (doc.get("hometown") or "").strip()
    values = sanitize_values_lifestyle(doc.get("values_lifestyle"))

    checks = [
        (len(photos) >= 1, 18, "photo_1", "Add a profile photo", "photos"),
        (len(photos) >= 2, 10, "photo_2", "Add another photo", "photos"),
        (len(bio) >= 12, 14, "bio", "Write a short bio about yourself", "edit_profile"),
        (len(prompts) >= 1, 14, "prompt_1", "Answer a profile prompt", "prompts"),
        (len(prompts) >= 2, 8, "prompt_2", "Answer one more prompt", "prompts"),
        (bool(intent), 10, "intent", "Add your dating intention", "edit_profile"),
        (len(interests) >= 3, 8, "interests", "Pick at least 3 interests", "edit_profile"),
        (bool(doc.get("mbti")), 8, "mbti", "Complete personality assessment", "onboarding"),
        (len(values) >= 4, 6, "values", "Share your Values & Lifestyle", "values"),
        (bool(work or hometown), 4, "details", "Add work or hometown", "edit_profile"),
    ]
    score = sum(w for ok, w, _, _, _ in checks if ok)
    suggestions = [
        {"id": sid, "label": label, "action": action}
        for ok, _, sid, label, action in checks
        if not ok
    ]
    return {"percent": min(100, score), "suggestions": suggestions[:4]}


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
        "values_lifestyle": sanitize_values_lifestyle(doc.get("values_lifestyle")),
        "dealbreakers": sanitize_dealbreakers(doc.get("dealbreakers")),
        "tour_state": {
            str(k): bool(v) for k, v in (doc.get("tour_state") or {}).items()
        },
        "profile_completion": compute_profile_completion(doc),
        "notif_messages": bool(doc.get("notif_messages", True)),
        "notif_matches_likes": bool(doc.get("notif_matches_likes", True)),
        "notif_calls": bool(doc.get("notif_calls", True)),
        "notif_dates": bool(doc.get("notif_dates", True)),
        "notif_show_preview": bool(doc.get("notif_show_preview", True)),
    }
