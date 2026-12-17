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

    async def connect(self, user_id: str, websocket: WebSocket) -> None:
        await websocket.accept()
        self._connections.setdefault(user_id, set()).add(websocket)

    def disconnect(self, user_id: str, websocket: WebSocket) -> None:
        sockets = self._connections.get(user_id)
        if not sockets:
            return
        sockets.discard(websocket)
        if not sockets:
            self._connections.pop(user_id, None)

    def is_online(self, user_id: str) -> bool:
        return bool(self._connections.get(user_id))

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
                    res = await db.messages.update_many(
                        {"sender_id": other_id, "receiver_id": user_id, "read": {"$ne": True}},
                        {"$set": {"read": True}},
                    )
                    await db.notifications.update_many(
                        {"user_id": user_id, "type": "message", "actor_id": other_id, "read": False},
                        {"$set": {"read": True}},
                    )
                    if res.modified_count > 0:
                        await ws_manager.send_to_user(
                            other_id,
                            {"type": "read_receipt", "reader_id": user_id},
                        )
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
