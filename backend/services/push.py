"""Centralized Firebase Cloud Messaging (FCM) push notification abstraction.

Responsibilities:
- Initialize Firebase Admin SDK from environment variables (never hardcoded secrets)
- Enforce privacy settings, notification categories, server-side mutes, and blocks
- Avoid duplicate notifications when recipient already has an active foreground WS
- Support typed Vynk events (messages, social, dates, calls, missed calls)
- Disable permanently unregistered/invalid tokens automatically on Firebase error
"""

from __future__ import annotations

import asyncio
from datetime import datetime, timezone
from enum import Enum
import json
import logging
import os
from typing import Any

from bson import ObjectId

try:
    import firebase_admin
    from firebase_admin import credentials, messaging
except Exception:  # pragma: no cover - optional runtime guard if package missing
    firebase_admin = None  # type: ignore[assignment]
    credentials = None  # type: ignore[assignment]
    messaging = None  # type: ignore[assignment]

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import now_utc
else:
    from database.connection import get_db
    from database.models import now_utc

logger = logging.getLogger("vynk.push")


class PushEventType(str, Enum):
    MESSAGE = "message"
    MATCH = "match"
    LIKE = "like"
    SUPER_LIKE = "super_like"
    COMPLIMENT = "compliment"
    DATE_INVITE = "date_invite"
    DATE_ACCEPTED = "date_accepted"
    DATE_DECLINED = "date_declined"
    DATE_RESCHEDULED = "date_rescheduled"
    DATE_CANCELLED = "date_cancelled"
    INCOMING_VOICE_CALL = "incoming_voice_call"
    INCOMING_VIDEO_CALL = "incoming_video_call"
    CALL_CANCELLED = "call_cancelled"
    MISSED_CALL = "missed_call"


CHANNEL_MESSAGES = "vynk_messages_v1"
CHANNEL_SOCIAL = "vynk_social_v1"
CHANNEL_DATES = "vynk_dates_v1"
CHANNEL_CALLS = "vynk_calls_v2"


class PushNotificationService:
    def __init__(self) -> None:
        self._app: Any = None
        self._init_attempted = False

    def _ensure_initialized(self) -> bool:
        if self._app is not None:
            return True
        if self._init_attempted:
            return False
        self._init_attempted = True

        if firebase_admin is None or messaging is None:
            logger.info("firebase-admin not installed; push delivery dormant.")
            return False

        try:
            if firebase_admin._apps:
                self._app = firebase_admin.get_app()
                return True
        except Exception:
            pass

        raw_json = os.getenv("FIREBASE_SERVICE_ACCOUNT_JSON", "").strip()
        cred_path = (
            os.getenv("FIREBASE_CREDENTIALS_PATH", "").strip()
            or os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
        )

        try:
            if raw_json:
                info = json.loads(raw_json)
                cred = credentials.Certificate(info)
                self._app = firebase_admin.initialize_app(cred)
                return True
            if cred_path and os.path.isfile(cred_path):
                cred = credentials.Certificate(cred_path)
                self._app = firebase_admin.initialize_app(cred)
                return True
        except Exception as exc:
            logger.warning("Failed to initialize Firebase Admin SDK: %s", type(exc).__name__)
            return False

        logger.info(
            "Firebase credentials not configured (FIREBASE_SERVICE_ACCOUNT_JSON / GOOGLE_APPLICATION_CREDENTIALS)."
        )
        return False

    @property
    def is_configured(self) -> bool:
        return self._ensure_initialized()

    @staticmethod
    def _channel_for(event_type: PushEventType) -> str:
        if event_type in (
            PushEventType.INCOMING_VOICE_CALL,
            PushEventType.INCOMING_VIDEO_CALL,
            PushEventType.CALL_CANCELLED,
        ):
            return CHANNEL_CALLS
        if event_type in (
            PushEventType.MATCH,
            PushEventType.LIKE,
            PushEventType.SUPER_LIKE,
        ):
            return CHANNEL_SOCIAL
        if event_type in (
            PushEventType.DATE_INVITE,
            PushEventType.DATE_ACCEPTED,
            PushEventType.DATE_DECLINED,
            PushEventType.DATE_RESCHEDULED,
            PushEventType.DATE_CANCELLED,
        ):
            return CHANNEL_DATES
        return CHANNEL_MESSAGES

    @staticmethod
    def _is_muted_for_actor(recipient_doc: dict, actor_id: str | None) -> bool:
        if not actor_id:
            return False
        mutes = recipient_doc.get("muted_conversations") or {}
        if not isinstance(mutes, dict):
            return False
        val = mutes.get(actor_id)
        if not val:
            return False
        if val == "forever":
            return True
        try:
            cleaned = str(val).strip()
            if cleaned.endswith("Z"):
                cleaned = cleaned[:-1] + "+00:00"
            until = datetime.fromisoformat(cleaned)
            if until.tzinfo is None:
                until = until.replace(tzinfo=timezone.utc)
            return until > now_utc()
        except Exception:
            return False

    @staticmethod
    def _preference_allows(recipient_doc: dict, event_type: PushEventType) -> bool:
        if event_type in (
            PushEventType.MESSAGE,
            PushEventType.COMPLIMENT,
        ):
            return bool(recipient_doc.get("notif_messages", True))
        if event_type in (
            PushEventType.MATCH,
            PushEventType.LIKE,
            PushEventType.SUPER_LIKE,
        ):
            return bool(recipient_doc.get("notif_matches_likes", True))
        if event_type in (
            PushEventType.INCOMING_VOICE_CALL,
            PushEventType.INCOMING_VIDEO_CALL,
            PushEventType.MISSED_CALL,
        ):
            if not bool(recipient_doc.get("notif_calls", True)):
                return False
            if event_type == PushEventType.INCOMING_VOICE_CALL:
                return bool(recipient_doc.get("allow_voice_calls", True))
            if event_type == PushEventType.INCOMING_VIDEO_CALL:
                return bool(recipient_doc.get("allow_video_calls", True))
            return True
        if event_type in (
            PushEventType.DATE_INVITE,
            PushEventType.DATE_ACCEPTED,
            PushEventType.DATE_DECLINED,
            PushEventType.DATE_RESCHEDULED,
            PushEventType.DATE_CANCELLED,
        ):
            return bool(recipient_doc.get("notif_dates", True))
        return True

    @staticmethod
    def _apply_privacy(
        recipient_doc: dict,
        event_type: PushEventType,
        title: str,
        body: str,
        actor_name: str,
    ) -> tuple[str, str]:
        show_preview = bool(recipient_doc.get("notif_show_preview", True))
        if show_preview:
            return title, body
        if event_type in (PushEventType.MESSAGE, PushEventType.COMPLIMENT):
            first = (actor_name or "").strip().split(" ")[0] or "Someone"
            return f"New message from {first}", "You have a new message on Vynk"
        if event_type in (
            PushEventType.DATE_INVITE,
            PushEventType.DATE_ACCEPTED,
            PushEventType.DATE_DECLINED,
            PushEventType.DATE_RESCHEDULED,
            PushEventType.DATE_CANCELLED,
        ):
            return "Vynk", "You have a date plan update"
        return title, body

    async def send_event(
        self,
        *,
        recipient_id: str,
        event_type: PushEventType,
        title: str,
        body: str,
        data: dict[str, Any] | None = None,
        actor_id: str | None = None,
        actor_name: str = "",
        skip_if_foreground_ws: bool = True,
        data_only: bool = False,
        high_priority: bool = False,
        ttl_seconds: int | None = None,
        collapse_tag: str | None = None,
    ) -> dict[str, int]:
        """Authorize, apply privacy/mutes, and deliver FCM across recipient's active devices."""
        if not ObjectId.is_valid(recipient_id):
            return {"sent": 0, "disabled": 0}
        if actor_id and actor_id == recipient_id:
            return {"sent": 0, "disabled": 0}

        if __package__ and __package__.startswith("backend"):
            from ..routes.ws import ws_manager
        else:
            from routes.ws import ws_manager

        if skip_if_foreground_ws and ws_manager.is_foreground_online(recipient_id):
            return {"sent": 0, "disabled": 0}

        db = get_db()
        recipient = await db.users.find_one(
            {"_id": ObjectId(recipient_id)},
            {
                "blocked_users": 1,
                "muted_conversations": 1,
                "allow_voice_calls": 1,
                "allow_video_calls": 1,
                "notif_messages": 1,
                "notif_matches_likes": 1,
                "notif_calls": 1,
                "notif_dates": 1,
                "notif_show_preview": 1,
            },
        )
        if not recipient:
            return {"sent": 0, "disabled": 0}

        if actor_id:
            if actor_id in set(recipient.get("blocked_users") or []):
                return {"sent": 0, "disabled": 0}
            if ObjectId.is_valid(actor_id):
                actor_doc = await db.users.find_one(
                    {"_id": ObjectId(actor_id)},
                    {"blocked_users": 1},
                )
                if not actor_doc or recipient_id in set(actor_doc.get("blocked_users") or []):
                    return {"sent": 0, "disabled": 0}

        if event_type != PushEventType.CALL_CANCELLED and not self._preference_allows(
            recipient, event_type
        ):
            return {"sent": 0, "disabled": 0}

        if event_type in (PushEventType.MESSAGE, PushEventType.COMPLIMENT) and self._is_muted_for_actor(
            recipient, actor_id
        ):
            return {"sent": 0, "disabled": 0}

        tokens_docs = await db.device_push_tokens.find(
            {"user_id": recipient_id, "enabled": True},
            {"_id": 1, "fcm_token": 1, "device_id": 1},
        ).to_list(length=20)
        if not tokens_docs:
            return {"sent": 0, "disabled": 0}

        if not self._ensure_initialized():
            return {"sent": 0, "disabled": 0}

        safe_title, safe_body = self._apply_privacy(
            recipient, event_type, title, body, actor_name
        )
        channel_id = self._channel_for(event_type)

        payload_data: dict[str, str] = {"push_type": event_type.value}
        for k, v in (data or {}).items():
            if v is not None:
                payload_data[str(k)] = str(v)

        sent_count = 0
        disabled_tokens: list[str] = []

        for tdoc in tokens_docs:
            token = (tdoc.get("fcm_token") or "").strip()
            if not token:
                continue
            ok, invalid = await asyncio.to_thread(
                self._send_single_sync,
                token=token,
                title=safe_title,
                body=safe_body,
                data=payload_data,
                channel_id=channel_id,
                data_only=data_only,
                high_priority=high_priority,
                ttl_seconds=ttl_seconds,
                collapse_tag=collapse_tag,
            )
            if ok:
                sent_count += 1
            elif invalid:
                disabled_tokens.append(token)

        if disabled_tokens:
            ts = now_utc().isoformat()
            await db.device_push_tokens.update_many(
                {"fcm_token": {"$in": disabled_tokens}},
                {"$set": {"enabled": False, "disabled_reason": "unregistered", "updated_at": ts}},
            )

        return {"sent": sent_count, "disabled": len(disabled_tokens)}

    def _send_single_sync(
        self,
        *,
        token: str,
        title: str,
        body: str,
        data: dict[str, str],
        channel_id: str,
        data_only: bool,
        high_priority: bool,
        ttl_seconds: int | None,
        collapse_tag: str | None,
    ) -> tuple[bool, bool]:
        """Blocking Firebase Admin SDK call run inside worker thread."""
        assert messaging is not None
        android_kwargs: dict[str, Any] = {
            "priority": "high" if (high_priority or data_only) else "normal",
        }
        if ttl_seconds is not None:
            from datetime import timedelta

            android_kwargs["ttl"] = timedelta(seconds=ttl_seconds)

        if data_only:
            msg = messaging.Message(
                token=token,
                data=data,
                android=messaging.AndroidConfig(**android_kwargs),
            )
        else:
            android_kwargs["notification"] = messaging.AndroidNotification(
                title=title,
                body=body,
                channel_id=channel_id,
                tag=collapse_tag,
            )
            msg = messaging.Message(
                token=token,
                notification=messaging.Notification(title=title, body=body),
                data=data,
                android=messaging.AndroidConfig(**android_kwargs),
            )

        try:
            messaging.send(msg, app=self._app)
            return True, False
        except Exception as exc:
            err_name = type(exc).__name__
            err_msg = str(exc).lower()
            is_invalid = (
                "UnregisteredError" in err_name
                or "not-registered" in err_msg
                or "registration-token-not-registered" in err_msg
                or "requested entity was not found" in err_msg
                or "invalid-registration-token" in err_msg
            )
            if not is_invalid:
                logger.warning("FCM delivery failed (%s)", err_name)
            return False, is_invalid


push_service = PushNotificationService()
