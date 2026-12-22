"""Backend unit tests for FCM push delivery, device tokens, mutes, blocks, and call lifecycle."""

import asyncio
from datetime import timedelta
import os
import sys

from bson import ObjectId
from fastapi import HTTPException
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from backend.database.models import DevicePushTokenRegisterRequest, MuteConversationRequest, now_utc
from backend.routes import calls as calls_route
from backend.routes import chat as chat_route
from backend.routes import notifications as notif_route
from backend.routes.ws import ws_manager
from backend.services.push import PushEventType, PushNotificationService


class _FakeResult:
    def __init__(self, modified_count=1, inserted_id=None):
        self.modified_count = modified_count
        self.inserted_id = inserted_id or ObjectId()


class _FakeCursor:
    def __init__(self, docs):
        self._docs = list(docs)

    def sort(self, key, direction):
        self._docs.sort(key=lambda d: d.get(key, ""), reverse=(direction == -1))
        return self

    async def to_list(self, length=100):
        return list(self._docs[:length])


class _FakeCollection:
    def __init__(self, docs=None):
        self.docs = list(docs or [])

    @staticmethod
    def _matches(doc, filt):
        for k, v in filt.items():
            if k == "$or":
                if not any(_FakeCollection._matches(doc, sub) for sub in v):
                    return False
                continue
            val = doc
            for part in k.split("."):
                if isinstance(val, dict):
                    val = val.get(part)
                else:
                    val = None
                    break
            if isinstance(v, dict):
                if "$ne" in v and val == v["$ne"]:
                    return False
                if "$in" in v and val not in v["$in"]:
                    return False
            else:
                if val != v:
                    return False
        return True

    async def find_one(self, filt, proj=None):
        for d in self.docs:
            if self._matches(d, filt):
                return dict(d)
        return None

    def find(self, filt, proj=None):
        matched = [dict(d) for d in self.docs if self._matches(d, filt)]
        return _FakeCursor(matched)

    async def count_documents(self, filt):
        return sum(1 for d in self.docs if self._matches(d, filt))

    async def insert_one(self, doc):
        d = dict(doc)
        d.setdefault("_id", ObjectId())
        self.docs.append(d)
        return _FakeResult(inserted_id=d["_id"])

    async def update_one(self, filt, update, upsert=False):
        target = None
        for d in self.docs:
            if self._matches(d, filt):
                target = d
                break
        if target is None:
            if not upsert:
                return _FakeResult(modified_count=0)
            target = {"_id": ObjectId()}
            for k, v in filt.items():
                if not k.startswith("$") and not isinstance(v, dict):
                    target[k] = v
            self.docs.append(target)
            for k, v in (update.get("$setOnInsert") or {}).items():
                target[k] = v
        self._apply_update(target, update)
        return _FakeResult(modified_count=1)

    async def update_many(self, filt, update):
        count = 0
        for d in self.docs:
            if self._matches(d, filt):
                self._apply_update(d, update)
                count += 1
        return _FakeResult(modified_count=count)

    async def find_one_and_update(self, filt, update, return_document=True):
        for d in self.docs:
            if self._matches(d, filt):
                self._apply_update(d, update)
                return dict(d)
        return None

    @staticmethod
    def _apply_update(doc, update):
        for k, v in (update.get("$set") or {}).items():
            parts = k.split(".")
            cur = doc
            for p in parts[:-1]:
                cur = cur.setdefault(p, {})
            cur[parts[-1]] = v
        for k in (update.get("$unset") or {}).keys():
            parts = k.split(".")
            cur = doc
            for p in parts[:-1]:
                cur = cur.get(p) if isinstance(cur, dict) else None
            if isinstance(cur, dict):
                cur.pop(parts[-1], None)


class _FakeDB:
    def __init__(self, users=None, tokens=None, calls=None, notifications=None):
        self.users = _FakeCollection(users)
        self.device_push_tokens = _FakeCollection(tokens)
        self.call_sessions = _FakeCollection(calls)
        self.notifications = _FakeCollection(notifications)


def _run(coro):
    return asyncio.run(coro)


def test_device_registration_multi_device_and_logout(monkeypatch):
    u1 = ObjectId()
    u2 = ObjectId()
    db = _FakeDB(users=[{"_id": u1}, {"_id": u2}])
    monkeypatch.setattr(notif_route, "get_db", lambda: db)

    # Register two separate devices for u1
    _run(
        notif_route.register_device_push_token(
            DevicePushTokenRegisterRequest(
                device_id="dev_phone_1", platform="android", fcm_token="tok_aaaaaaaaaaaaaaa1"
            ),
            user_id=str(u1),
        )
    )
    _run(
        notif_route.register_device_push_token(
            DevicePushTokenRegisterRequest(
                device_id="dev_phone_2", platform="ios", fcm_token="tok_bbbbbbbbbbbbbbb2"
            ),
            user_id=str(u1),
        )
    )
    assert len([d for d in db.device_push_tokens.docs if d["enabled"]]) == 2

    # Logout dev_phone_1 only — dev_phone_2 must remain enabled!
    _run(notif_route.unregister_device_push_token("dev_phone_1", user_id=str(u1)))
    by_dev = {d["device_id"]: d for d in db.device_push_tokens.docs}
    assert by_dev["dev_phone_1"]["enabled"] is False
    assert by_dev["dev_phone_2"]["enabled"] is True

    # Re-registering tok_bbbbbbbbbbbbbbb2 to u2 reassigns and disables old u1 mapping
    _run(
        notif_route.register_device_push_token(
            DevicePushTokenRegisterRequest(
                device_id="dev_phone_2", platform="android", fcm_token="tok_bbbbbbbbbbbbbbb2"
            ),
            user_id=str(u2),
        )
    )
    active_u1 = [d for d in db.device_push_tokens.docs if d["user_id"] == str(u1) and d["enabled"]]
    active_u2 = [d for d in db.device_push_tokens.docs if d["user_id"] == str(u2) and d["enabled"]]
    assert len(active_u1) == 0
    assert len(active_u2) == 1


def test_push_respects_privacy_mute_blocks_and_invalid_token_cleanup(monkeypatch):
    sender = ObjectId()
    recipient = ObjectId()
    db = _FakeDB(
        users=[
            {"_id": sender, "blocked_users": []},
            {
                "_id": recipient,
                "blocked_users": [],
                "notif_messages": True,
                "notif_show_preview": False,
                "muted_conversations": {},
            },
        ],
        tokens=[
            {"user_id": str(recipient), "device_id": "d1", "fcm_token": "valid_tok_1234567890", "enabled": True},
            {"user_id": str(recipient), "device_id": "d2", "fcm_token": "stale_tok_1234567890", "enabled": True},
        ],
    )
    import backend.services.push as push_mod

    monkeypatch.setattr(push_mod, "get_db", lambda: db)
    monkeypatch.setattr(ws_manager, "is_foreground_online", lambda _: False)

    sent_payloads = []
    svc = PushNotificationService()
    monkeypatch.setattr(svc, "_ensure_initialized", lambda: True)

    def _fake_send(*, token, title, body, data, channel_id, data_only, high_priority, ttl_seconds, collapse_tag):
        if "stale" in token:
            return False, True
        sent_payloads.append({"token": token, "title": title, "body": body, "data": data, "channel": channel_id})
        return True, False

    monkeypatch.setattr(svc, "_send_single_sync", _fake_send)

    res = _run(
        svc.send_event(
            recipient_id=str(recipient),
            event_type=PushEventType.MESSAGE,
            title="Tara",
            body="Are we still on for tomorrow?",
            actor_id=str(sender),
            actor_name="Tara Singh",
        )
    )
    assert res == {"sent": 1, "disabled": 1}
    assert len(sent_payloads) == 1
    # Lockscreen privacy hides message content!
    assert sent_payloads[0]["title"] == "New message from Tara"
    assert sent_payloads[0]["body"] == "You have a new message on Vynk"
    # Invalid stale token automatically disabled
    stale_doc = [d for d in db.device_push_tokens.docs if d["device_id"] == "d2"][0]
    assert stale_doc["enabled"] is False

    # Muted conversation suppresses normal message push
    monkeypatch.setattr(notif_route, "get_db", lambda: db)
    _run(
        notif_route.set_conversation_mute(
            str(sender),
            MuteConversationRequest(duration_seconds=3600),
            user_id=str(recipient),
        )
    )
    res_muted = _run(
        svc.send_event(
            recipient_id=str(recipient),
            event_type=PushEventType.MESSAGE,
            title="Tara",
            body="Ping!",
            actor_id=str(sender),
            actor_name="Tara",
        )
    )
    assert res_muted == {"sent": 0, "disabled": 0}

    # Foreground WS suppresses duplicate non-call FCM push
    db.users.docs[1]["muted_conversations"] = {}
    monkeypatch.setattr(ws_manager, "is_foreground_online", lambda _: True)
    res_fg = _run(
        svc.send_event(
            recipient_id=str(recipient),
            event_type=PushEventType.MESSAGE,
            title="Tara",
            body="Online msg",
            actor_id=str(sender),
            actor_name="Tara",
        )
    )
    assert res_fg == {"sent": 0, "disabled": 0}


def test_call_session_lifecycle_blocks_cancel_and_missed_expiry(monkeypatch):
    caller = ObjectId()
    recipient = ObjectId()
    db = _FakeDB(
        users=[
            {"_id": caller, "first_name": "Tara", "last_name": "S", "blocked_users": []},
            {
                "_id": recipient,
                "first_name": "Ayush",
                "last_name": "P",
                "blocked_users": [],
                "allow_voice_calls": True,
                "allow_video_calls": True,
            },
        ],
        tokens=[{"user_id": str(recipient), "device_id": "d1", "fcm_token": "tok_call_1234567890", "enabled": True}],
    )
    monkeypatch.setattr(calls_route, "get_db", lambda: db)
    monkeypatch.setattr(calls_route, "_schedule_expiry", lambda _cid: None)

    push_calls = []

    async def _fake_push(**kwargs):
        push_calls.append(kwargs)
        return {"sent": 1, "disabled": 0}

    monkeypatch.setattr(calls_route.push_service, "send_event", _fake_push)
    monkeypatch.setattr(ws_manager, "is_online", lambda _: False)

    # Start outgoing voice call to offline recipient -> wakes via data-only high-priority FCM
    session = _run(
        calls_route.start_call_session(
            caller_id=str(caller),
            recipient_id=str(recipient),
            call_type="voice",
            call_id="call_test_1",
        )
    )
    assert session["status"] == "ringing"
    assert push_calls[0]["event_type"] == PushEventType.INCOMING_VOICE_CALL
    assert push_calls[0]["data_only"] is True
    assert push_calls[0]["high_priority"] is True

    # Caller cancels while ringing -> status becomes cancelled and sends CALL_CANCELLED push
    res_cancel = _run(
        calls_route.respond_to_call_session(
            call_id="call_test_1",
            actor_id=str(caller),
            action="cancel",
        )
    )
    assert res_cancel["status"] == "cancelled"
    assert push_calls[-1]["event_type"] == PushEventType.CALL_CANCELLED

    # Expired call transitions to missed and cannot be accepted later
    expired_at = (now_utc() - timedelta(seconds=5)).isoformat()
    db.call_sessions.docs.append(
        {
            "call_id": "call_expired_1",
            "caller_id": str(caller),
            "recipient_id": str(recipient),
            "caller_name": "Tara S",
            "call_type": "video",
            "status": "ringing",
            "created_at": expired_at,
            "expires_at": expired_at,
        }
    )
    with pytest.raises(HTTPException) as exc:
        _run(
            calls_route.respond_to_call_session(
                call_id="call_expired_1",
                actor_id=str(recipient),
                action="accept",
            )
        )
    assert exc.value.status_code == 410
    assert any(n["type"] == "missed_call" for n in db.notifications.docs)
    assert any(p["event_type"] == PushEventType.MISSED_CALL for p in push_calls)

    # Blocked user cannot start a call
    db.users.docs[1]["blocked_users"] = [str(caller)]
    with pytest.raises(HTTPException) as blk_exc:
        _run(
            calls_route.start_call_session(
                caller_id=str(caller),
                recipient_id=str(recipient),
                call_type="voice",
                call_id="call_blocked_1",
            )
        )
    assert blk_exc.value.status_code == 403


def test_ice_servers_supports_dynamic_cloudflare_and_metered_turn(monkeypatch):
    chat_route._TURN_CACHE.update({"expires_at": 0.0, "servers": [], "cache_key": ""})
    monkeypatch.setenv("CLOUDFLARE_TURN_KEY_ID", "cf_key_1")
    monkeypatch.setenv("CLOUDFLARE_TURN_API_TOKEN", "cf_tok_1")
    monkeypatch.setenv("METERED_TURN_DOMAIN", "https://vynk.metered.live/")
    monkeypatch.setenv("METERED_TURN_API_KEY", "met_key_1")
    monkeypatch.setenv("TURN_URLS", "turn:custom.example.com:3478")
    monkeypatch.setenv("TURN_USERNAME", "u1")
    monkeypatch.setenv("TURN_CREDENTIAL", "p1")

    class _FakeResp:
        def __init__(self, status_code, payload):
            self.status_code = status_code
            self._payload = payload

        def json(self):
            return self._payload

    class _FakeClient:
        def __init__(self, *args, **kwargs):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return False

        async def post(self, url, **kwargs):
            assert "cf_key_1" in url
            return _FakeResp(
                200,
                {"iceServers": {"urls": ["turn:turn.cloudflare.com:3478"], "username": "cf", "credential": "c"}},
            )

        async def get(self, url, **kwargs):
            assert url == "https://vynk.metered.live/api/v1/turn/credentials"
            return _FakeResp(
                200,
                [{"urls": "turn:global.relay.metered.ca:443?transport=tcp", "username": "m", "credential": "k"}],
            )

    monkeypatch.setattr(chat_route.httpx, "AsyncClient", _FakeClient)
    res = _run(chat_route.get_ice_servers(user_id="user_1"))
    urls = [str(entry.get("urls")) for entry in res["iceServers"]]
    assert any("stun.l.google.com" in u for u in urls)
    assert any("turn.cloudflare.com" in u for u in urls)
    assert any("global.relay.metered.ca" in u for u in urls)
    assert any("custom.example.com" in u for u in urls)
