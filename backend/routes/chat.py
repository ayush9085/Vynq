"""Chat routes — simple message store in MongoDB."""

from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        ChatMessageRequest,
        ChatMessageResponse,
        now_utc,
    )
    from .user import get_current_user_id
else:
    from database.connection import get_db
    from database.models import ChatMessageRequest, ChatMessageResponse, now_utc
    from routes.user import get_current_user_id

router = APIRouter(prefix="/api/chat", tags=["chat"])


@router.post("/send", response_model=ChatMessageResponse)
async def send_message(
    payload: ChatMessageRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()

    sender = await db.users.find_one({"_id": ObjectId(user_id)})
    if not sender:
        raise HTTPException(status_code=404, detail="Sender not found")

    if not ObjectId.is_valid(payload.receiver_id):
        raise HTTPException(status_code=404, detail="Receiver not found")

    receiver = await db.users.find_one({"_id": ObjectId(payload.receiver_id)})
    if not receiver:
        raise HTTPException(status_code=404, detail="Receiver not found")

    now = now_utc()
    ts = now.isoformat()
    doc = {
        "sender_id": user_id,
        "receiver_id": payload.receiver_id,
        "content": payload.content,
        "timestamp": ts,
    }
    result = await db.messages.insert_one(doc)

    sender_name = f"{sender.get('first_name', '')} {sender.get('last_name', '')}".strip()
    display_sender = sender_name or (sender.get("username") or "Someone")

    if payload.receiver_id != user_id:
        preview = payload.content.strip()
        if len(preview) > 100:
            preview = preview[:97] + "..."
        await db.notifications.insert_one(
            {
                "user_id": payload.receiver_id,
                "type": "message",
                "title": f"Message from {display_sender}",
                "body": preview,
                "actor_id": user_id,
                "ref_id": str(result.inserted_id),
                "created_at": ts,
                "read": False,
            }
        )

    return ChatMessageResponse(
        id=str(result.inserted_id),
        sender_id=user_id,
        receiver_id=payload.receiver_id,
        content=payload.content,
        timestamp=ts,
        sender_name=sender_name,
    )


@router.get("/conversation/{other_user_id}", response_model=list[ChatMessageResponse])
async def get_conversation(
    other_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()

    cursor = db.messages.find(
        {
            "$or": [
                {"sender_id": user_id, "receiver_id": other_user_id},
                {"sender_id": other_user_id, "receiver_id": user_id},
            ]
        }
    ).sort("_id", 1)

    messages = await cursor.to_list(length=200)

    # Mark incoming message notifications from this user as read.
    await db.notifications.update_many(
        {
            "user_id": user_id,
            "type": "message",
            "actor_id": other_user_id,
            "read": False,
        },
        {"$set": {"read": True}},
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
                content=msg["content"],
                timestamp=msg["timestamp"],
                sender_name=sender_name,
            )
        )

    return results


@router.get("/conversations", response_model=list[dict])
async def list_conversations(user_id: str = Depends(get_current_user_id)):
    """List unique conversations with last message preview."""
    db = get_db()

    cursor = db.messages.find(
        {"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]}
    ).sort("_id", -1)

    messages = await cursor.to_list(length=500)

    latest_by_other: dict[str, dict] = {}
    for msg in messages:
        other_id = msg["receiver_id"] if msg["sender_id"] == user_id else msg["sender_id"]
        if other_id not in latest_by_other:
            latest_by_other[other_id] = msg

    other_oids = [ObjectId(oid) for oid in latest_by_other if ObjectId.is_valid(oid)]
    users_by_id: dict[str, dict] = {}
    if other_oids:
        user_docs = await db.users.find(
            {"_id": {"$in": other_oids}},
            {"first_name": 1, "last_name": 1, "username": 1, "mbti": 1, "photo_version": 1},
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
        name = "Unknown"
        mbti = ""
        username = None
        photo_version = None
        if other:
            name = f"{other.get('first_name', '')} {other.get('last_name', '')}".strip() or "Vynk Member"
            mbti = other.get("mbti") or ""
            username = other.get("username")
            photo_version = other.get("photo_version")

        conversations.append(
            {
                "user_id": other_id,
                "name": name,
                "username": username,
                "mbti": mbti,
                "photo_version": photo_version,
                "last_message": msg["content"],
                "timestamp": msg["timestamp"],
                "is_sender": msg["sender_id"] == user_id,
                "unread_count": unread_counts.get(other_id, 0),
            }
        )

    return conversations
