"""Persistent call session lifecycle + FCM wake-up & WebSocket signaling bridge."""

import asyncio
from datetime import timedelta
import uuid

from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import CallRespondRequest, CallStartRequest, now_utc
    from ..services.push import PushEventType, push_service
    from .user import get_current_user_id
    from .ws import ws_manager
else:
    from database.connection import get_db
    from database.models import CallRespondRequest, CallStartRequest, now_utc
    from services.push import PushEventType, push_service
    from routes.user import get_current_user_id
    from routes.ws import ws_manager

router = APIRouter(prefix="/api/calls", tags=["calls"])

CALL_RING_TTL_SECONDS = 40
_expiry_tasks: dict[str, asyncio.Task] = {}


def _serialize_call(doc: dict) -> dict:
    return {
        "call_id": doc["call_id"],
        "caller_id": doc["caller_id"],
        "recipient_id": doc["recipient_id"],
        "caller_name": doc.get("caller_name", "Vynk Match"),
        "caller_mbti": doc.get("caller_mbti", ""),
        "caller_photo_version": doc.get("caller_photo_version"),
        "call_type": doc.get("call_type", "voice"),
        "status": doc.get("status", "ringing"),
        "created_at": doc.get("created_at", ""),
        "expires_at": doc.get("expires_at", ""),
        "accepted_at": doc.get("accepted_at"),
        "ended_at": doc.get("ended_at"),
        "end_reason": doc.get("end_reason"),
    }


def _is_expired(doc: dict) -> bool:
    exp = doc.get("expires_at")
    if not exp or doc.get("status") != "ringing":
        return False
    try:
        from datetime import datetime, timezone

        cleaned = str(exp).strip()
        if cleaned.endswith("Z"):
            cleaned = cleaned[:-1] + "+00:00"
        dt = datetime.fromisoformat(cleaned)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return now_utc() >= dt
    except Exception:
        return False


async def mark_call_missed_if_ringing(call_id: str) -> dict | None:
    """Atomically transition a ringing call to `missed` and send missed-call alerts."""
    db = get_db()
    ts = now_utc().isoformat()
    updated = await db.call_sessions.find_one_and_update(
        {"call_id": call_id, "status": "ringing"},
        {
            "$set": {
                "status": "missed",
                "ended_at": ts,
                "end_reason": "missed",
            }
        },
        return_document=True,
    )
    if not updated:
        return None

    caller_id = updated["caller_id"]
    recipient_id = updated["recipient_id"]
    caller_name = updated.get("caller_name", "Vynk Match")
    call_type = updated.get("call_type", "voice")
    label = "video call" if call_type == "video" else "voice call"

    await ws_manager.send_to_user(
        caller_id,
        {
            "type": "call_rejected",
            "call_id": call_id,
            "reason": "missed",
            "message": "No answer",
        },
    )
    await ws_manager.send_to_user(
        recipient_id,
        {"type": "call_end", "call_id": call_id, "reason": "missed"},
    )

    notif_doc = {
        "user_id": recipient_id,
        "type": "missed_call",
        "title": f"Missed {label} from {caller_name}",
        "body": "Tap to open chat",
        "actor_id": caller_id,
        "ref_id": call_id,
        "created_at": ts,
        "read": False,
    }
    ins = await db.notifications.insert_one(notif_doc)

    # Dismiss any lingering incoming-call full-screen alert first
    await push_service.send_event(
        recipient_id=recipient_id,
        event_type=PushEventType.CALL_CANCELLED,
        title="Call ended",
        body="Missed call",
        actor_id=caller_id,
        actor_name=caller_name,
        data={"type": "call_cancelled", "call_id": call_id},
        skip_if_foreground_ws=False,
        data_only=True,
        high_priority=True,
        ttl_seconds=30,
    )
    await push_service.send_event(
        recipient_id=recipient_id,
        event_type=PushEventType.MISSED_CALL,
        title=f"Missed {label} from {caller_name}",
        body="Tap to return message",
        actor_id=caller_id,
        actor_name=caller_name,
        data={
            "type": "missed_call",
            "event_id": str(ins.inserted_id),
            "actor_id": caller_id,
            "actor_name": caller_name,
            "actor_mbti": updated.get("caller_mbti", ""),
            "actor_photo_version": updated.get("caller_photo_version"),
            "call_id": call_id,
            "call_type": call_type,
        },
        skip_if_foreground_ws=True,
        data_only=False,
        high_priority=False,
        collapse_tag=f"missed_{call_id}",
    )
    return updated


def _schedule_expiry(call_id: str) -> None:
    existing = _expiry_tasks.pop(call_id, None)
    if existing and not existing.done():
        existing.cancel()

    async def _timer() -> None:
        try:
            await asyncio.sleep(CALL_RING_TTL_SECONDS)
            await mark_call_missed_if_ringing(call_id)
        except asyncio.CancelledError:
            pass
        finally:
            _expiry_tasks.pop(call_id, None)

    _expiry_tasks[call_id] = asyncio.create_task(_timer())


async def start_call_session(
    *,
    caller_id: str,
    recipient_id: str,
    call_type: str,
    call_id: str | None = None,
) -> dict:
    """Create persistent call session, validate permissions, notify via WS or high-priority FCM."""
    if not recipient_id or recipient_id == caller_id or not ObjectId.is_valid(recipient_id):
        raise HTTPException(status_code=400, detail="Invalid recipient")

    db = get_db()
    target = await db.users.find_one(
        {"_id": ObjectId(recipient_id)},
        {"allow_voice_calls": 1, "allow_video_calls": 1, "blocked_users": 1},
    )
    caller = (
        await db.users.find_one(
            {"_id": ObjectId(caller_id)},
            {"blocked_users": 1, "first_name": 1, "last_name": 1, "mbti": 1, "photo_version": 1},
        )
        if ObjectId.is_valid(caller_id)
        else None
    )
    if not target or not caller:
        raise HTTPException(status_code=404, detail="User could not be reached")

    if caller_id in set(target.get("blocked_users") or []) or recipient_id in set(
        caller.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="User could not be reached")

    allowed = (
        bool(target.get("allow_video_calls", True))
        if call_type == "video"
        else bool(target.get("allow_voice_calls", True))
    )
    if not allowed:
        label = "video calls" if call_type == "video" else "voice calls"
        raise HTTPException(status_code=403, detail=f"User has turned off {label} in settings")

    has_ws = ws_manager.is_online(recipient_id)
    has_push = (
        await db.device_push_tokens.count_documents({"user_id": recipient_id, "enabled": True})
    ) > 0
    if not has_ws and not has_push:
        raise HTTPException(status_code=409, detail="User is currently offline")

    resolved_call_id = (call_id or "").strip() or str(uuid.uuid4())
    caller_name = (
        f"{caller.get('first_name', '')} {caller.get('last_name', '')}".strip()
        or "Vynk Match"
    )
    now = now_utc()
    ts = now.isoformat()
    exp_ts = (now + timedelta(seconds=CALL_RING_TTL_SECONDS)).isoformat()

    session_doc = {
        "call_id": resolved_call_id,
        "caller_id": caller_id,
        "recipient_id": recipient_id,
        "caller_name": caller_name,
        "caller_mbti": caller.get("mbti") or "",
        "caller_photo_version": caller.get("photo_version"),
        "call_type": "video" if call_type == "video" else "voice",
        "status": "ringing",
        "created_at": ts,
        "expires_at": exp_ts,
        "accepted_at": None,
        "ended_at": None,
        "end_reason": None,
    }
    await db.call_sessions.update_one(
        {"call_id": resolved_call_id},
        {"$setOnInsert": session_doc},
        upsert=True,
    )
    _schedule_expiry(resolved_call_id)

    ws_invite_payload = {
        "type": "call_invite",
        "call_id": resolved_call_id,
        "call_type": session_doc["call_type"],
        "caller_id": caller_id,
        "caller_name": caller_name,
        "caller_mbti": session_doc["caller_mbti"],
        "caller_photo_version": session_doc["caller_photo_version"],
        "expires_at": exp_ts,
    }
    if has_ws:
        await ws_manager.send_to_user(recipient_id, ws_invite_payload)

    push_type = (
        PushEventType.INCOMING_VIDEO_CALL
        if session_doc["call_type"] == "video"
        else PushEventType.INCOMING_VOICE_CALL
    )
    await push_service.send_event(
        recipient_id=recipient_id,
        event_type=push_type,
        title=caller_name,
        body="Incoming Vynk video call" if session_doc["call_type"] == "video" else "Incoming Vynk voice call",
        actor_id=caller_id,
        actor_name=caller_name,
        data={
            "type": "call_invite",
            "call_id": resolved_call_id,
            "call_type": session_doc["call_type"],
            "caller_id": caller_id,
            "caller_name": caller_name,
            "caller_mbti": session_doc["caller_mbti"],
            "caller_photo_version": session_doc["caller_photo_version"] or "",
            "expires_at": exp_ts,
        },
        skip_if_foreground_ws=False,
        data_only=True,
        high_priority=True,
        ttl_seconds=CALL_RING_TTL_SECONDS,
    )
    return session_doc


async def respond_to_call_session(
    *,
    call_id: str,
    actor_id: str,
    action: str,
    reason: str | None = None,
) -> dict:
    db = get_db()
    doc = await db.call_sessions.find_one({"call_id": call_id})
    if not doc:
        raise HTTPException(status_code=404, detail="Call not found")

    if actor_id not in (doc["caller_id"], doc["recipient_id"]):
        raise HTTPException(status_code=403, detail="Not part of this call")

    if _is_expired(doc):
        await mark_call_missed_if_ringing(call_id)
        raise HTTPException(status_code=410, detail="Call has already ended")

    cur_status = doc["status"]
    ts = now_utc().isoformat()

    if action == "accept":
        if actor_id != doc["recipient_id"]:
            raise HTTPException(status_code=403, detail="Only recipient can accept")
        if cur_status != "ringing":
            raise HTTPException(status_code=409, detail=f"Call is already {cur_status}")
        updated = await db.call_sessions.find_one_and_update(
            {"call_id": call_id, "status": "ringing"},
            {"$set": {"status": "accepted", "accepted_at": ts}},
            return_document=True,
        )
        t = _expiry_tasks.pop(call_id, None)
        if t and not t.done():
            t.cancel()
        await ws_manager.send_to_user(
            doc["caller_id"],
            {"type": "call_accept", "call_id": call_id, "sender_id": actor_id},
        )
        return _serialize_call(updated)

    if action == "decline":
        if actor_id != doc["recipient_id"]:
            raise HTTPException(status_code=403, detail="Only recipient can decline")
        if cur_status != "ringing":
            return _serialize_call(doc)
        updated = await db.call_sessions.find_one_and_update(
            {"call_id": call_id, "status": "ringing"},
            {"$set": {"status": "declined", "ended_at": ts, "end_reason": reason or "declined"}},
            return_document=True,
        )
        t = _expiry_tasks.pop(call_id, None)
        if t and not t.done():
            t.cancel()
        await ws_manager.send_to_user(
            doc["caller_id"],
            {
                "type": "call_decline",
                "call_id": call_id,
                "sender_id": actor_id,
                "reason": reason or "declined",
            },
        )
        return _serialize_call(updated)

    if action == "cancel":
        if actor_id != doc["caller_id"]:
            raise HTTPException(status_code=403, detail="Only caller can cancel")
        if cur_status != "ringing":
            return _serialize_call(doc)
        updated = await db.call_sessions.find_one_and_update(
            {"call_id": call_id, "status": "ringing"},
            {"$set": {"status": "cancelled", "ended_at": ts, "end_reason": "cancelled"}},
            return_document=True,
        )
        t = _expiry_tasks.pop(call_id, None)
        if t and not t.done():
            t.cancel()
        await ws_manager.send_to_user(
            doc["recipient_id"],
            {"type": "call_end", "call_id": call_id, "sender_id": actor_id, "reason": "cancelled"},
        )
        await push_service.send_event(
            recipient_id=doc["recipient_id"],
            event_type=PushEventType.CALL_CANCELLED,
            title="Call cancelled",
            body="Caller hung up",
            actor_id=doc["caller_id"],
            data={"type": "call_cancelled", "call_id": call_id},
            skip_if_foreground_ws=False,
            data_only=True,
            high_priority=True,
            ttl_seconds=30,
        )
        return _serialize_call(updated)

    # action == "end"
    next_status = "cancelled" if (cur_status == "ringing" and actor_id == doc["caller_id"]) else "ended"
    if cur_status in ("ringing", "accepted"):
        updated = await db.call_sessions.find_one_and_update(
            {"call_id": call_id},
            {"$set": {"status": next_status, "ended_at": ts, "end_reason": next_status}},
            return_document=True,
        )
        t = _expiry_tasks.pop(call_id, None)
        if t and not t.done():
            t.cancel()
        other_id = doc["recipient_id"] if actor_id == doc["caller_id"] else doc["caller_id"]
        await ws_manager.send_to_user(
            other_id,
            {"type": "call_end", "call_id": call_id, "sender_id": actor_id, "reason": next_status},
        )
        if next_status == "cancelled":
            await push_service.send_event(
                recipient_id=doc["recipient_id"],
                event_type=PushEventType.CALL_CANCELLED,
                title="Call cancelled",
                body="Caller hung up",
                actor_id=doc["caller_id"],
                data={"type": "call_cancelled", "call_id": call_id},
                skip_if_foreground_ws=False,
                data_only=True,
                high_priority=True,
                ttl_seconds=30,
            )
        return _serialize_call(updated)
    return _serialize_call(doc)


@router.post("/start")
async def api_start_call(
    payload: CallStartRequest,
    user_id: str = Depends(get_current_user_id),
):
    doc = await start_call_session(
        caller_id=user_id,
        recipient_id=payload.recipient_id,
        call_type=payload.call_type,
        call_id=payload.call_id,
    )
    return _serialize_call(doc)


@router.post("/{call_id}/respond")
async def api_respond_call(
    call_id: str,
    payload: CallRespondRequest,
    user_id: str = Depends(get_current_user_id),
):
    return await respond_to_call_session(
        call_id=call_id,
        actor_id=user_id,
        action=payload.action,
        reason=payload.reason,
    )


@router.get("/active")
async def api_active_calls(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    docs = await db.call_sessions.find(
        {"recipient_id": user_id, "status": "ringing"}
    ).sort("created_at", -1).to_list(length=5)
    active = []
    for d in docs:
        if _is_expired(d):
            await mark_call_missed_if_ringing(d["call_id"])
        else:
            active.append(_serialize_call(d))
    return {"calls": active}


@router.get("/{call_id}")
async def api_get_call(
    call_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    doc = await db.call_sessions.find_one({"call_id": call_id})
    if not doc:
        raise HTTPException(status_code=404, detail="Call not found")
    if user_id not in (doc["caller_id"], doc["recipient_id"]):
        raise HTTPException(status_code=403, detail="Not part of this call")
    if _is_expired(doc):
        missed = await mark_call_missed_if_ringing(call_id)
        if missed:
            doc = missed
    return _serialize_call(doc)
