"""Real-time WebSocket connection manager and endpoint."""

import json
from typing import Any

from bson import ObjectId
from fastapi import APIRouter, Query, WebSocket, WebSocketDisconnect

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import now_utc
    from ..security import decode_token
else:
    from database.connection import get_db
    from database.models import now_utc
    from security import decode_token

router = APIRouter(tags=["websocket"])


class ConnectionManager:
    def __init__(self) -> None:
        self._connections: dict[str, set[WebSocket]] = {}
        self._foreground: dict[WebSocket, bool] = {}
        self._active_chat: dict[WebSocket, str | None] = {}

    async def connect(self, user_id: str, websocket: WebSocket) -> None:
        await websocket.accept()
        self._connections.setdefault(user_id, set()).add(websocket)
        self._foreground[websocket] = True
        self._active_chat[websocket] = None

    def disconnect(self, user_id: str, websocket: WebSocket) -> None:
        self._foreground.pop(websocket, None)
        self._active_chat.pop(websocket, None)
        sockets = self._connections.get(user_id)
        if not sockets:
            return
        sockets.discard(websocket)
        if not sockets:
            self._connections.pop(user_id, None)

    def set_presence(
        self,
        websocket: WebSocket,
        *,
        foreground: bool,
        active_chat_user_id: str | None = None,
    ) -> None:
        self._foreground[websocket] = foreground
        self._active_chat[websocket] = active_chat_user_id if foreground else None

    def is_online(self, user_id: str) -> bool:
        return bool(self._connections.get(user_id))

    def is_foreground_online(self, user_id: str) -> bool:
        sockets = self._connections.get(user_id)
        if not sockets:
            return False
        return any(self._foreground.get(ws, False) for ws in sockets)

    async def send_to_user(self, user_id: str, payload: dict[str, Any]) -> None:
        sockets = list(self._connections.get(user_id, ()))
        if not sockets:
            return
        text = json.dumps(payload, default=str)
        dead: list[WebSocket] = []
        for ws in sockets:
            try:
                await ws.send_text(text)
            except Exception:
                dead.append(ws)
        for ws in dead:
            self.disconnect(user_id, ws)


ws_manager = ConnectionManager()


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket, token: str = Query(default="")):
    payload = decode_token(token) if token else None
    if not payload or "user_id" not in payload:
        await websocket.close(code=4401)
        return

    user_id = str(payload["user_id"])
    await ws_manager.connect(user_id, websocket)
    if ObjectId.is_valid(user_id):
        await get_db().users.update_one(
            {"_id": ObjectId(user_id)},
            {"$set": {"last_active_at": now_utc().isoformat()}},
        )

    try:
        while True:
            raw = await websocket.receive_text()
            try:
                msg = json.loads(raw)
            except Exception:
                continue

            if not isinstance(msg, dict):
                continue

            event_type = msg.get("type")
            if event_type == "ping":
                if ObjectId.is_valid(user_id):
                    await get_db().users.update_one(
                        {"_id": ObjectId(user_id)},
                        {"$set": {"last_active_at": now_utc().isoformat()}},
                    )
                await websocket.send_text(json.dumps({"type": "pong"}))
            elif event_type == "presence_state":
                ws_manager.set_presence(
                    websocket,
                    foreground=bool(msg.get("foreground", True)),
                    active_chat_user_id=(
                        str(msg["active_chat_user_id"])
                        if msg.get("active_chat_user_id")
                        else None
                    ),
                )
            elif event_type == "typing":
                target_id = str(msg.get("to") or "")
                if target_id:
                    await ws_manager.send_to_user(
                        target_id,
                        {
                            "type": "typing",
                            "sender_id": user_id,
                            "is_typing": bool(msg.get("is_typing", False)),
                        },
                    )
            elif event_type == "read":
                other_id = str(msg.get("to") or "")
                if other_id:
                    db = get_db()
                    me_doc = (
                        await db.users.find_one(
                            {"_id": ObjectId(user_id)},
                            {"send_read_receipts": 1},
                        )
                        if ObjectId.is_valid(user_id)
                        else None
                    )
                    send_receipts = bool((me_doc or {}).get("send_read_receipts", True))
                    res = await db.messages.update_many(
                        {"sender_id": other_id, "receiver_id": user_id, "read": {"$ne": True}},
                        {"$set": {"read": True}},
                    )
                    await db.notifications.update_many(
                        {"user_id": user_id, "type": "message", "actor_id": other_id, "read": False},
                        {"$set": {"read": True}},
                    )
                    if res.modified_count > 0 and send_receipts:
                        await ws_manager.send_to_user(
                            other_id,
                            {"type": "read_receipt", "reader_id": user_id},
                        )
            elif event_type == "call_invite":
                target_id = str(msg.get("to") or "")
                call_id = str(msg.get("call_id") or "")
                call_type = "video" if msg.get("call_type") == "video" else "voice"
                if not target_id or target_id == user_id or not ObjectId.is_valid(target_id):
                    continue
                db = get_db()
                target = await db.users.find_one(
                    {"_id": ObjectId(target_id)},
                    {"allow_voice_calls": 1, "allow_video_calls": 1, "blocked_users": 1},
                )
                caller_blk = (
                    await db.users.find_one(
                        {"_id": ObjectId(user_id)},
                        {"blocked_users": 1},
                    )
                    if ObjectId.is_valid(user_id)
                    else None
                )
                if not target:
                    await ws_manager.send_to_user(
                        user_id,
                        {
                            "type": "call_rejected",
                            "call_id": call_id,
                            "reason": "not_found",
                            "message": "User could not be reached",
                        },
                    )
                    continue
                if user_id in set(target.get("blocked_users") or []) or target_id in set(
                    (caller_blk or {}).get("blocked_users") or []
                ):
                    await ws_manager.send_to_user(
                        user_id,
                        {
                            "type": "call_rejected",
                            "call_id": call_id,
                            "reason": "unavailable",
                            "message": "User could not be reached",
                        },
                    )
                    continue
                allowed = (
                    bool(target.get("allow_video_calls", True))
                    if call_type == "video"
                    else bool(target.get("allow_voice_calls", True))
                )
                if not allowed:
                    label = "video calls" if call_type == "video" else "voice calls"
                    await ws_manager.send_to_user(
                        user_id,
                        {
                            "type": "call_rejected",
                            "call_id": call_id,
                            "reason": "calls_disabled",
                            "message": f"User has turned off {label} in settings",
                        },
                    )
                    continue
                if not ws_manager.is_online(target_id):
                    await ws_manager.send_to_user(
                        user_id,
                        {
                            "type": "call_rejected",
                            "call_id": call_id,
                            "reason": "offline",
                            "message": "User is currently offline",
                        },
                    )
                    continue
                caller = (
                    await db.users.find_one(
                        {"_id": ObjectId(user_id)},
                        {"first_name": 1, "last_name": 1, "mbti": 1, "photo_version": 1},
                    )
                    if ObjectId.is_valid(user_id)
                    else None
                )
                caller_name = (
                    f"{caller.get('first_name', '')} {caller.get('last_name', '')}".strip()
                    if caller
                    else ""
                ) or "Vynk Match"
                await ws_manager.send_to_user(
                    target_id,
                    {
                        "type": "call_invite",
                        "call_id": call_id,
                        "call_type": call_type,
                        "caller_id": user_id,
                        "caller_name": caller_name,
                        "caller_mbti": (caller or {}).get("mbti") or "",
                        "caller_photo_version": (caller or {}).get("photo_version"),
                    },
                )
            elif event_type in (
                "call_accept",
                "call_decline",
                "call_offer",
                "call_answer",
                "call_ice",
                "call_end",
            ):
                target_id = str(msg.get("to") or "")
                if target_id:
                    forwarded = dict(msg)
                    forwarded["sender_id"] = user_id
                    forwarded.pop("to", None)
                    await ws_manager.send_to_user(target_id, forwarded)
    except WebSocketDisconnect:
        ws_manager.disconnect(user_id, websocket)
    except Exception:
        ws_manager.disconnect(user_id, websocket)
    finally:
        if ObjectId.is_valid(user_id):
            try:
                await get_db().users.update_one(
                    {"_id": ObjectId(user_id)},
                    {"$set": {"last_active_at": now_utc().isoformat()}},
                )
            except Exception:
                pass
