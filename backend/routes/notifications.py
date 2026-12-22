"""Notification feed, read-state, device push registration, and mute routes."""

from datetime import timedelta

from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        DevicePushTokenRegisterRequest,
        MarkNotificationsReadRequest,
        MuteConversationRequest,
        NotificationEvent,
        NotificationFeedResponse,
        now_utc,
    )
    from .user import get_current_user_id
else:
    from database.connection import get_db
    from database.models import (
        DevicePushTokenRegisterRequest,
        MarkNotificationsReadRequest,
        MuteConversationRequest,
        NotificationEvent,
        NotificationFeedResponse,
        now_utc,
    )
    from routes.user import get_current_user_id

router = APIRouter(prefix="/api/notifications", tags=["notifications"])


@router.get("/feed", response_model=NotificationFeedResponse)
async def get_notification_feed(user_id: str = Depends(get_current_user_id)):
    db = get_db()

    cursor = db.notifications.find({"user_id": user_id}).sort("_id", -1).limit(30)
    docs = await cursor.to_list(length=30)

    actor_oids = list(
        {ObjectId(d["actor_id"]) for d in docs if ObjectId.is_valid(d.get("actor_id", ""))}
    )
    actors_by_id: dict[str, dict] = {}
    if actor_oids:
        actor_docs = await db.users.find(
            {"_id": {"$in": actor_oids}},
            {"first_name": 1, "last_name": 1, "username": 1, "mbti": 1, "photo_version": 1},
        ).to_list(length=len(actor_oids))
        actors_by_id = {str(a["_id"]): a for a in actor_docs}

    events: list[NotificationEvent] = []
    for d in docs:
        aid = d.get("actor_id", "")
        actor = actors_by_id.get(aid)
        actor_name = ""
        actor_username = None
        actor_mbti = ""
        actor_photo_version = None
        if actor:
            actor_name = f"{actor.get('first_name', '')} {actor.get('last_name', '')}".strip()
            actor_username = actor.get("username")
            actor_mbti = actor.get("mbti") or ""
            actor_photo_version = actor.get("photo_version")

        events.append(
            NotificationEvent(
                id=str(d["_id"]),
                type=d.get("type", "info"),
                title=d.get("title", "Vynk"),
                body=d.get("body", ""),
                actor_id=aid,
                actor_name=actor_name or (actor_username or "Someone"),
                actor_username=actor_username,
                actor_mbti=actor_mbti,
                actor_photo_version=actor_photo_version,
                ref_id=d.get("ref_id"),
                created_at=d.get("created_at", ""),
                read=bool(d.get("read", False)),
            )
        )

    unread_messages = await db.notifications.count_documents(
        {"user_id": user_id, "type": "message", "read": False}
    )
    unread_likes = await db.notifications.count_documents(
        {"user_id": user_id, "type": {"$in": ["like", "super_like", "match"]}, "read": False}
    )

    return NotificationFeedResponse(
        unread_count=unread_messages + unread_likes,
        unread_messages_count=unread_messages,
        unread_likes_count=unread_likes,
        events=events,
    )


@router.post("/read")
async def mark_notifications_read(
    payload: MarkNotificationsReadRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    query: dict = {"user_id": user_id, "read": False}
    if payload.ids:
        valid_oids = [ObjectId(i) for i in payload.ids if ObjectId.is_valid(i)]
        if valid_oids:
            query["_id"] = {"$in": valid_oids}
    if payload.type:
        if payload.type == "likes":
            query["type"] = {"$in": ["like", "super_like", "match"]}
        else:
            query["type"] = payload.type
    if payload.actor_id:
        query["actor_id"] = payload.actor_id

    result = await db.notifications.update_many(query, {"$set": {"read": True}})
    return {"marked_read": result.modified_count}


@router.post("/device")
async def register_device_push_token(
    payload: DevicePushTokenRegisterRequest,
    user_id: str = Depends(get_current_user_id),
):
    """Register or refresh an FCM token scoped to `(user_id, device_id)`."""
    db = get_db()
    ts = now_utc().isoformat()
    token = payload.fcm_token.strip()
    device_id = payload.device_id.strip()

    # If the same physical device token was previously linked to a different logged-out account,
    # ensure that old mapping stops receiving notifications for the previous account.
    await db.device_push_tokens.update_many(
        {
            "fcm_token": token,
            "user_id": {"$ne": user_id},
            "enabled": True,
        },
        {"$set": {"enabled": False, "disabled_reason": "reassigned", "updated_at": ts}},
    )

    await db.device_push_tokens.update_one(
        {"user_id": user_id, "device_id": device_id},
        {
            "$set": {
                "user_id": user_id,
                "device_id": device_id,
                "platform": payload.platform,
                "fcm_token": token,
                "enabled": True,
                "disabled_reason": None,
                "updated_at": ts,
                "last_seen_at": ts,
            },
            "$setOnInsert": {"created_at": ts},
        },
        upsert=True,
    )
    return {"status": "registered", "device_id": device_id, "platform": payload.platform}


@router.delete("/device/{device_id}")
async def unregister_device_push_token(
    device_id: str,
    user_id: str = Depends(get_current_user_id),
):
    """Disable push delivery on logout for ONLY this device without affecting other devices."""
    db = get_db()
    ts = now_utc().isoformat()
    res = await db.device_push_tokens.update_many(
        {"user_id": user_id, "device_id": device_id.strip(), "enabled": True},
        {"$set": {"enabled": False, "disabled_reason": "logout", "updated_at": ts}},
    )
    return {"status": "unregistered", "device_id": device_id, "modified": res.modified_count}


@router.put("/mute/{peer_user_id}")
async def set_conversation_mute(
    peer_user_id: str,
    payload: MuteConversationRequest,
    user_id: str = Depends(get_current_user_id),
):
    """Persist per-conversation mute window server-side so FCM skips muted notifications."""
    if not ObjectId.is_valid(user_id):
        raise HTTPException(status_code=400, detail="Invalid user")
    db = get_db()
    key = f"muted_conversations.{peer_user_id}"
    if payload.duration_seconds == 0:
        await db.users.update_one({"_id": ObjectId(user_id)}, {"$unset": {key: ""}})
        return {"muted": False}
    value = (
        "forever"
        if payload.duration_seconds is None
        else (now_utc() + timedelta(seconds=payload.duration_seconds)).isoformat()
    )
    await db.users.update_one({"_id": ObjectId(user_id)}, {"$set": {key: value}})
    return {"muted": True, "until": value}
