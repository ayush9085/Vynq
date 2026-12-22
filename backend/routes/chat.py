"""Chat routes — MongoDB message store + real-time WebSocket push."""

import base64
from datetime import timedelta
import os
import time
import uuid

import httpx
from bson import Binary, ObjectId
from fastapi import APIRouter, Depends, HTTPException, Response

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        ChatAudioUploadRequest,
        ChatEditRequest,
        ChatGameVoteRequest,
        ChatMessageRequest,
        ChatMessageResponse,
        ChatReactionRequest,
        DisappearSettingsRequest,
        PhotoUploadRequest,
        now_utc,
    )
    from .user import _detect_image_content_type, get_current_user_id
    from .ws import ws_manager
    from ..services.push import PushEventType, push_service
else:
    from database.connection import get_db
    from database.models import (
        ChatAudioUploadRequest,
        ChatEditRequest,
        ChatGameVoteRequest,
        ChatMessageRequest,
        ChatMessageResponse,
        ChatReactionRequest,
        DisappearSettingsRequest,
        PhotoUploadRequest,
        now_utc,
    )
    from routes.user import _detect_image_content_type, get_current_user_id
    from routes.ws import ws_manager
    from services.push import PushEventType, push_service

router = APIRouter(prefix="/api/chat", tags=["chat"])


_TURN_CACHE: dict[str, object] = {"expires_at": 0.0, "servers": [], "cache_key": ""}


def _normalize_domain(raw: str) -> str:
    cleaned = raw.strip().removeprefix("https://").removeprefix("http://")
    return cleaned.split("/")[0].strip()


async def _fetch_dynamic_turn_servers() -> list[dict]:
    """Fetch ephemeral TURN credentials from Cloudflare or Metered when configured."""
    cf_key = os.getenv("CLOUDFLARE_TURN_KEY_ID", "").strip()
    cf_token = os.getenv("CLOUDFLARE_TURN_API_TOKEN", "").strip()
    metered_domain = _normalize_domain(os.getenv("METERED_TURN_DOMAIN", ""))
    metered_key = os.getenv("METERED_TURN_API_KEY", "").strip()

    cache_key = f"{cf_key}:{bool(cf_token)}:{metered_domain}:{bool(metered_key)}"
    now_ts = time.monotonic()
    cached = _TURN_CACHE.get("servers") or []
    if (
        cached
        and _TURN_CACHE.get("cache_key") == cache_key
        and float(_TURN_CACHE.get("expires_at") or 0.0) > now_ts
    ):
        return list(cached)  # type: ignore[arg-type]

    fetched: list[dict] = []
    try:
        async with httpx.AsyncClient(timeout=5.0) as client:
            if cf_key and cf_token:
                resp = await client.post(
                    f"https://rtc.live.cloudflare.com/v1/turn/keys/{cf_key}/credentials/generate-ice-servers",
                    headers={"Authorization": f"Bearer {cf_token}"},
                    json={"ttl": 86400},
                )
                if resp.status_code < 400:
                    body = resp.json()
                    ice = body.get("iceServers") if isinstance(body, dict) else body
                    if isinstance(ice, list):
                        fetched.extend(e for e in ice if isinstance(e, dict))
                    elif isinstance(ice, dict):
                        fetched.append(ice)
            if metered_domain and metered_key:
                resp = await client.get(
                    f"https://{metered_domain}/api/v1/turn/credentials",
                    params={"apiKey": metered_key},
                )
                if resp.status_code < 400:
                    body = resp.json()
                    if isinstance(body, list):
                        fetched.extend(e for e in body if isinstance(e, dict))
    except Exception:
        return []

    if fetched:
        _TURN_CACHE["cache_key"] = cache_key
        _TURN_CACHE["servers"] = fetched
        _TURN_CACHE["expires_at"] = now_ts + 600.0
    return fetched


@router.get("/ice-servers")
async def get_ice_servers(user_id: str = Depends(get_current_user_id)):
    servers: list[dict] = [
        {"urls": "stun:stun.l.google.com:19302"},
        {"urls": "stun:stun1.l.google.com:19302"},
        {"urls": "stun:stun2.l.google.com:19302"},
        {"urls": "stun:stun.cloudflare.com:3478"},
    ]
    dynamic_turn = await _fetch_dynamic_turn_servers()
    if dynamic_turn:
        servers.extend(dynamic_turn)
    turn_url = os.getenv("TURN_URLS", "").strip()
    if turn_url:
        entry: dict = {"urls": [u.strip() for u in turn_url.split(",") if u.strip()]}
        if os.getenv("TURN_USERNAME"):
            entry["username"] = os.getenv("TURN_USERNAME")
        if os.getenv("TURN_CREDENTIAL"):
            entry["credential"] = os.getenv("TURN_CREDENTIAL")
        servers.append(entry)
    return {"iceServers": servers}


@router.patch("/disappear/{other_user_id}")
async def set_disappear_timer(
    other_user_id: str,
    payload: DisappearSettingsRequest,
    user_id: str = Depends(get_current_user_id),
):
    pair = sorted([user_id, other_user_id])
    db = get_db()
    await db.chat_settings.update_one(
        {"pair": pair},
        {"$set": {"pair": pair, "disappear_hours": payload.hours, "updated_by": user_id}},
        upsert=True,
    )
    return {"disappear_hours": payload.hours}


@router.get("/disappear/{other_user_id}")
async def get_disappear_timer(
    other_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    pair = sorted([user_id, other_user_id])
    db = get_db()
    doc = await db.chat_settings.find_one({"pair": pair})
    return {"disappear_hours": int((doc or {}).get("disappear_hours") or 0)}


@router.post("/upload-image")
async def upload_chat_image(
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
        raise HTTPException(status_code=413, detail="Image must be under 1.5 MB")

    detected_ct = _detect_image_content_type(image_bytes, content_type.lower())
    if not detected_ct:
        raise HTTPException(status_code=400, detail="Unsupported image format")

    db = get_db()
    image_id = f"{int(time.time() * 1000)}_{uuid.uuid4().hex[:8]}"
    await db.chat_images.insert_one(
        {
            "image_id": image_id,
            "user_id": user_id,
            "content_type": detected_ct,
            "data": Binary(image_bytes),
            "created_at": now_utc().isoformat(),
        }
    )
    return {"image_id": image_id, "content_type": detected_ct}


@router.get("/image/{image_id}")
async def get_chat_image(image_id: str):
    db = get_db()
    doc = await db.chat_images.find_one({"image_id": image_id})
    if not doc or not doc.get("data"):
        raise HTTPException(status_code=404, detail="Image not found")
    return Response(
        content=bytes(doc["data"]),
        media_type=doc.get("content_type", "image/jpeg"),
        headers={"Cache-Control": "public, max-age=86400"},
    )


@router.post("/upload-audio")
async def upload_chat_audio(
    payload: ChatAudioUploadRequest,
    user_id: str = Depends(get_current_user_id),
):
    raw_b64 = payload.audio_base64.strip()
    content_type = payload.content_type.strip().lower()
    if raw_b64.startswith("data:") and ";base64," in raw_b64:
        header, raw_b64 = raw_b64.split(";base64,", 1)
        content_type = header.replace("data:", "").strip().lower() or content_type

    if not content_type.startswith("audio/") and not content_type.startswith("video/webm"):
        raise HTTPException(status_code=400, detail="Unsupported audio format")

    try:
        audio_bytes = base64.b64decode(raw_b64, validate=True)
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid base64 audio data")

    if len(audio_bytes) < 32:
        raise HTTPException(status_code=400, detail="Audio recording is too short")
    if len(audio_bytes) > 3_000_000:
        raise HTTPException(status_code=413, detail="Voice note must be under 3 MB")

    db = get_db()
    audio_id = f"aud_{int(time.time() * 1000)}_{uuid.uuid4().hex[:8]}"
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
    return {
        "audio_id": audio_id,
        "content_type": content_type,
        "duration_ms": int(payload.duration_ms),
    }


@router.get("/audio/{audio_id}")
async def get_chat_audio(audio_id: str):
    db = get_db()
    doc = await db.chat_audio.find_one({"audio_id": audio_id})
    if not doc or not doc.get("data"):
        raise HTTPException(status_code=404, detail="Audio not found")
    return Response(
        content=bytes(doc["data"]),
        media_type=doc.get("content_type", "audio/mp4"),
        headers={
            "Accept-Ranges": "bytes",
            "Cache-Control": "public, max-age=86400",
        },
    )


@router.post("/send", response_model=ChatMessageResponse)
async def send_message(
    payload: ChatMessageRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()

    content = payload.content.strip()
    if not content and not payload.image_id and not payload.audio_id and not payload.meta:
        raise HTTPException(status_code=400, detail="Message content, media, or card is required")

    sender = await db.users.find_one({"_id": ObjectId(user_id)})
    if not sender:
        raise HTTPException(status_code=404, detail="Sender not found")

    if not ObjectId.is_valid(payload.receiver_id):
        raise HTTPException(status_code=404, detail="Receiver not found")

    receiver = await db.users.find_one({"_id": ObjectId(payload.receiver_id)})
    if not receiver:
        raise HTTPException(status_code=404, detail="Receiver not found")

    if payload.receiver_id in set(sender.get("blocked_users", [])) or user_id in set(
        receiver.get("blocked_users", [])
    ):
        raise HTTPException(status_code=403, detail="Messaging unavailable for this user")

    reply_to: dict | None = None
    if payload.reply_to_id and ObjectId.is_valid(payload.reply_to_id):
        replied_msg = await db.messages.find_one({"_id": ObjectId(payload.reply_to_id)})
        if replied_msg:
            replied_sender = None
            if ObjectId.is_valid(replied_msg.get("sender_id", "")):
                replied_sender = await db.users.find_one(
                    {"_id": ObjectId(replied_msg["sender_id"])},
                    {"first_name": 1, "last_name": 1},
                )
            replied_name = (
                f"{replied_sender.get('first_name', '')} {replied_sender.get('last_name', '')}".strip()
                if replied_sender
                else "Member"
            )
            snippet = replied_msg.get("content") or (
                "🎤 Voice note"
                if replied_msg.get("audio_id")
                else ("📷 Photo" if replied_msg.get("image_id") else "")
            )
            if len(snippet) > 90:
                snippet = snippet[:87] + "..."
            reply_to = {
                "message_id": str(replied_msg["_id"]),
                "sender_name": replied_name,
                "content": snippet,
            }

    now = now_utc()
    ts = now.isoformat()
    pair = sorted([user_id, payload.receiver_id])
    chat_cfg = await db.chat_settings.find_one({"pair": pair})
    disappear_hours = int((chat_cfg or {}).get("disappear_hours") or 0)
    expires_at = (
        (now + timedelta(hours=disappear_hours)).isoformat()
        if disappear_hours > 0
        else None
    )

    doc = {
        "sender_id": user_id,
        "receiver_id": payload.receiver_id,
        "content": content,
        "timestamp": ts,
        "read": False,
        "image_id": payload.image_id,
        "audio_id": payload.audio_id,
        "audio_duration_ms": payload.audio_duration_ms,
        "reply_to": reply_to,
        "reactions": [],
        "edited": False,
        "pinned": False,
        "view_once": bool(payload.view_once),
        "viewed_once": False,
        "meta": payload.meta,
        "expires_at": expires_at,
    }
    result = await db.messages.insert_one(doc)
    msg_id = str(result.inserted_id)

    sender_name = f"{sender.get('first_name', '')} {sender.get('last_name', '')}".strip()
    display_sender = sender_name or (sender.get("username") or "Someone")

    response_obj = ChatMessageResponse(
        id=msg_id,
        sender_id=user_id,
        receiver_id=payload.receiver_id,
        content=content,
        timestamp=ts,
        sender_name=sender_name,
        read=False,
        image_id=payload.image_id,
        audio_id=payload.audio_id,
        audio_duration_ms=payload.audio_duration_ms,
        reply_to=reply_to,
        reactions=[],
        edited=False,
        pinned=False,
        view_once=bool(payload.view_once),
        viewed_once=False,
        meta=payload.meta,
    )

    if payload.receiver_id != user_id:
        preview = (
            content
            if content
            else (
                "🎤 Voice note"
                if payload.audio_id
                else ("⏱ View-once photo" if payload.view_once else "📷 Sent a photo")
            )
        )
        if len(preview) > 100:
            preview = preview[:97] + "..."
        notif_doc = {
            "user_id": payload.receiver_id,
            "type": "message",
            "title": f"Message from {display_sender}",
            "body": preview,
            "actor_id": user_id,
            "ref_id": msg_id,
            "created_at": ts,
            "read": False,
        }
        notif_res = await db.notifications.insert_one(notif_doc)

        await ws_manager.send_to_user(
            payload.receiver_id,
            {"type": "message", "data": response_obj.model_dump()},
        )
        await ws_manager.send_to_user(
            payload.receiver_id,
            {
                "type": "notification",
                "data": {
                    "id": str(notif_res.inserted_id),
                    "type": "message",
                    "title": notif_doc["title"],
                    "body": notif_doc["body"],
                    "actor_id": user_id,
                    "actor_name": display_sender,
                    "actor_username": sender.get("username"),
                    "actor_mbti": sender.get("mbti") or "",
                    "actor_photo_version": sender.get("photo_version"),
                    "ref_id": msg_id,
                    "created_at": ts,
                    "read": False,
                },
            },
        )
        push_body = (
            preview
            if content
            else (
                f"{display_sender} sent a voice message"
                if payload.audio_id
                else f"{display_sender} sent a photo"
            )
        )
        if payload.meta and payload.meta.get("type") == "date_invite":
            push_body = f"{display_sender} sent you a date invite"
        try:
            await push_service.send_event(
                recipient_id=payload.receiver_id,
                event_type=PushEventType.MESSAGE,
                title=display_sender,
                body=push_body,
                actor_id=user_id,
                actor_name=display_sender,
                data={
                    "type": "message",
                    "event_id": str(notif_res.inserted_id),
                    "message_id": msg_id,
                    "actor_id": user_id,
                    "actor_name": display_sender,
                    "actor_username": sender.get("username") or "",
                    "actor_mbti": sender.get("mbti") or "",
                    "actor_photo_version": sender.get("photo_version") or "",
                },
                skip_if_foreground_ws=True,
                collapse_tag=f"chat_{user_id}",
            )
        except Exception:
            pass

    return response_obj


@router.patch("/message/{message_id}")
async def edit_message(
    message_id: str,
    payload: ChatEditRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
    if msg.get("sender_id") != user_id:
        raise HTTPException(status_code=403, detail="Only the sender can edit a message")

    cleaned = payload.content.strip()
    if not cleaned:
        raise HTTPException(status_code=400, detail="Content cannot be empty")

    await db.messages.update_one(
        {"_id": ObjectId(message_id)},
        {"$set": {"content": cleaned, "edited": True}},
    )
    await ws_manager.send_to_user(
        msg["receiver_id"],
        {"type": "message_edited", "message_id": message_id, "content": cleaned},
    )
    return {"message_id": message_id, "content": cleaned, "edited": True}


@router.delete("/message/{message_id}")
async def delete_message(
    message_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
    if msg.get("sender_id") != user_id:
        raise HTTPException(status_code=403, detail="Only the sender can unsend a message")

    await db.messages.delete_one({"_id": ObjectId(message_id)})
    if msg.get("image_id"):
        await db.chat_images.delete_one({"image_id": msg["image_id"], "user_id": user_id})
    if msg.get("audio_id"):
        await db.chat_audio.delete_one({"audio_id": msg["audio_id"], "user_id": user_id})
    await ws_manager.send_to_user(
        msg["receiver_id"],
        {"type": "message_deleted", "message_id": message_id},
    )
    return {"status": "deleted", "message_id": message_id}


@router.post("/pin/{message_id}")
async def toggle_pin_message(
    message_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
    if user_id not in (msg.get("sender_id"), msg.get("receiver_id")):
        raise HTTPException(status_code=403, detail="Not part of this conversation")

    new_pinned = not bool(msg.get("pinned", False))
    await db.messages.update_one(
        {"_id": ObjectId(message_id)},
        {"$set": {"pinned": new_pinned}},
    )
    other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
    await ws_manager.send_to_user(
        other_id,
        {"type": "message_pinned", "message_id": message_id, "pinned": new_pinned},
    )
    return {"message_id": message_id, "pinned": new_pinned}


@router.post("/view-once/{message_id}")
async def mark_view_once_opened(
    message_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
    if user_id not in (msg.get("sender_id"), msg.get("receiver_id")):
        raise HTTPException(status_code=403, detail="Not part of this conversation")

    await db.messages.update_one(
        {"_id": ObjectId(message_id)},
        {"$set": {"viewed_once": True}},
    )
    if msg.get("image_id"):
        await db.chat_images.delete_one({"image_id": msg["image_id"]})

    other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
    await ws_manager.send_to_user(
        other_id,
        {"type": "message_viewed_once", "message_id": message_id},
    )
    return {"message_id": message_id, "viewed_once": True}


@router.post("/game-vote/{message_id}")
async def vote_chat_game(
    message_id: str,
    payload: ChatGameVoteRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg or not isinstance(msg.get("meta"), dict):
        raise HTTPException(status_code=404, detail="Interactive message not found")
    if user_id not in (msg.get("sender_id"), msg.get("receiver_id")):
        raise HTTPException(status_code=403, detail="Not part of this conversation")

    meta = dict(msg["meta"])
    votes = dict(meta.get("votes") or {})
    votes[user_id] = payload.choice
    meta["votes"] = votes
    if meta.get("type") == "date_invite":
        meta["status"] = payload.choice
    elif meta.get("type") == "duo_quiz":
        answers = dict(meta.get("answers") or {})
        answers[user_id] = payload.choice
        meta["answers"] = answers

    await db.messages.update_one(
        {"_id": ObjectId(message_id)},
        {"$set": {"meta": meta}},
    )
    other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
    await ws_manager.send_to_user(
        other_id,
        {"type": "message_meta_updated", "message_id": message_id, "meta": meta},
    )
    return {"message_id": message_id, "meta": meta}


@router.post("/react/{message_id}")
async def react_to_message(
    message_id: str,
    payload: ChatReactionRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(message_id):
        raise HTTPException(status_code=404, detail="Message not found")
    db = get_db()
    msg = await db.messages.find_one({"_id": ObjectId(message_id)})
    if not msg:
        raise HTTPException(status_code=404, detail="Message not found")
    if user_id not in (msg.get("sender_id"), msg.get("receiver_id")):
        raise HTTPException(status_code=403, detail="Not part of this conversation")

    reactions = list(msg.get("reactions") or [])
    existing_idx = next(
        (i for i, r in enumerate(reactions) if r.get("user_id") == user_id),
        -1,
    )
    if existing_idx != -1 and reactions[existing_idx].get("emoji") == payload.emoji:
        reactions.pop(existing_idx)
    elif existing_idx != -1:
        reactions[existing_idx] = {"user_id": user_id, "emoji": payload.emoji}
    else:
        reactions.append({"user_id": user_id, "emoji": payload.emoji})

    await db.messages.update_one(
        {"_id": ObjectId(message_id)},
        {"$set": {"reactions": reactions}},
    )

    other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
    await ws_manager.send_to_user(
        other_id,
        {
            "type": "reaction",
            "message_id": message_id,
            "reactions": reactions,
        },
    )

    return {"message_id": message_id, "reactions": reactions}


@router.get("/conversation/{other_user_id}", response_model=list[ChatMessageResponse])
async def get_conversation(
    other_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()

    now_iso = now_utc().isoformat()
    cursor = db.messages.find(
        {
            "$and": [
                {
                    "$or": [
                        {"sender_id": user_id, "receiver_id": other_user_id},
                        {"sender_id": other_user_id, "receiver_id": user_id},
                    ]
                },
                {
                    "$or": [
                        {"expires_at": None},
                        {"expires_at": {"$exists": False}},
                        {"expires_at": {"$gt": now_iso}},
                    ]
                },
            ]
        }
    ).sort("_id", 1)

    messages = await cursor.to_list(length=200)

    me_doc = await db.users.find_one({"_id": ObjectId(user_id)}, {"send_read_receipts": 1})
    send_receipts = bool((me_doc or {}).get("send_read_receipts", True))
    read_update = await db.messages.update_many(
        {"sender_id": other_user_id, "receiver_id": user_id, "read": {"$ne": True}},
        {"$set": {"read": True}},
    )
    await db.notifications.update_many(
        {
            "user_id": user_id,
            "type": "message",
            "actor_id": other_user_id,
            "read": False,
        },
        {"$set": {"read": True}},
    )
    if read_update.modified_count > 0 and send_receipts:
        await ws_manager.send_to_user(
            other_user_id,
            {"type": "read_receipt", "reader_id": user_id},
        )

    sender_oids = list(
        {ObjectId(m["sender_id"]) for m in messages if ObjectId.is_valid(m.get("sender_id", ""))}
    )
    users_by_id: dict[str, dict] = {}
    if sender_oids:
        user_docs = await db.users.find(
            {"_id": {"$in": sender_oids}},
            {"first_name": 1, "last_name": 1},
        ).to_list(length=len(sender_oids))
        users_by_id = {str(u["_id"]): u for u in user_docs}

    results = []
    for msg in messages:
        sender = users_by_id.get(msg["sender_id"])
        sender_name = ""
        if sender:
            sender_name = f"{sender.get('first_name', '')} {sender.get('last_name', '')}".strip()

        results.append(
            ChatMessageResponse(
                id=str(msg["_id"]),
                sender_id=msg["sender_id"],
                receiver_id=msg["receiver_id"],
                content=msg.get("content", ""),
                timestamp=msg["timestamp"],
                sender_name=sender_name,
                read=bool(msg.get("read", False)),
                image_id=msg.get("image_id"),
                audio_id=msg.get("audio_id"),
                audio_duration_ms=msg.get("audio_duration_ms"),
                reply_to=msg.get("reply_to"),
                reactions=list(msg.get("reactions") or []),
                edited=bool(msg.get("edited", False)),
                pinned=bool(msg.get("pinned", False)),
                view_once=bool(msg.get("view_once", False)),
                viewed_once=bool(msg.get("viewed_once", False)),
                meta=msg.get("meta"),
            )
        )

    return results


@router.get("/conversations", response_model=list[dict])
async def list_conversations(user_id: str = Depends(get_current_user_id)):
    """List unique conversations with last message preview."""
    db = get_db()

    me = (
        await db.users.find_one({"_id": ObjectId(user_id)}, {"blocked_users": 1})
        if ObjectId.is_valid(user_id)
        else None
    )
    blocked_ids = set((me or {}).get("blocked_users") or [])

    now_iso = now_utc().isoformat()
    cursor = db.messages.find(
        {
            "$and": [
                {"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]},
                {
                    "$or": [
                        {"expires_at": None},
                        {"expires_at": {"$exists": False}},
                        {"expires_at": {"$gt": now_iso}},
                    ]
                },
            ]
        }
    ).sort("_id", -1)

    messages = await cursor.to_list(length=500)

    latest_by_other: dict[str, dict] = {}
    for msg in messages:
        other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
        if other_id in blocked_ids:
            continue
        if other_id not in latest_by_other:
            latest_by_other[other_id] = msg

    other_oids = [ObjectId(oid) for oid in latest_by_other if ObjectId.is_valid(oid)]
    users_by_id: dict[str, dict] = {}
    if other_oids:
        user_docs = await db.users.find(
            {"_id": {"$in": other_oids}},
            {
                "first_name": 1,
                "last_name": 1,
                "username": 1,
                "mbti": 1,
                "photo_version": 1,
                "last_active_at": 1,
                "show_online_status": 1,
                "blocked_users": 1,
            },
        ).to_list(length=len(other_oids))
        users_by_id = {str(u["_id"]): u for u in user_docs}

    unread_counts: dict[str, int] = {}
    unread_cursor = db.notifications.find(
        {"user_id": user_id, "type": "message", "read": False},
        {"actor_id": 1},
    )
    async for notif in unread_cursor:
        aid = notif.get("actor_id", "")
        if aid:
            unread_counts[aid] = unread_counts.get(aid, 0) + 1

    conversations = []
    for other_id, msg in latest_by_other.items():
        other = users_by_id.get(other_id)
        if not other or user_id in set(other.get("blocked_users") or []):
            continue
        name = "Unknown"
        mbti = ""
        username = None
        photo_version = None
        last_active_at = None
        show_online = True
        if other:
            name = f"{other.get('first_name', '')} {other.get('last_name', '')}".strip() or "Vynk Member"
            mbti = other.get("mbti") or ""
            username = other.get("username")
            photo_version = other.get("photo_version")
            show_online = bool(other.get("show_online_status", True))
            last_active_at = other.get("last_active_at") if show_online else None

        preview = msg.get("content") or (
            "🎤 Voice note"
            if msg.get("audio_id")
            else (
                "⏱ View-once photo"
                if msg.get("view_once")
                else ("📷 Sent a photo" if msg.get("image_id") else "")
            )
        )
        conversations.append(
            {
                "user_id": other_id,
                "name": name,
                "username": username,
                "mbti": mbti,
                "photo_version": photo_version,
                "last_message": preview,
                "timestamp": msg["timestamp"],
                "is_sender": msg["sender_id"] == user_id,
                "your_turn": msg["sender_id"] != user_id,
                "unread_count": unread_counts.get(other_id, 0),
                "is_online": ws_manager.is_online(other_id) if show_online else False,
                "last_active_at": last_active_at,
            }
        )

    return conversations
