"""Structured Date Planner, Places search, Date safety check-ins, and private post-date feedback."""

import asyncio
from datetime import datetime, timezone
import json
import os
import urllib.parse
import urllib.request
from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException, Query

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import DatePlanCreateRequest, DatePlanRespondRequest, DateSafetyCheckInRequest, DateSafetyShareRequest, PostDateFeedbackRequest, now_utc
    from ..services.push import PushEventType, push_service
    from .user import get_current_user_id
    from .ws import ws_manager
else:
    from database.connection import get_db
    from database.models import DatePlanCreateRequest, DatePlanRespondRequest, DateSafetyCheckInRequest, DateSafetyShareRequest, PostDateFeedbackRequest, now_utc
    from services.push import PushEventType, push_service
    from routes.user import get_current_user_id
    from routes.ws import ws_manager

router = APIRouter(prefix="/api/dates", tags=["dates"])


def _parse_iso_utc(raw: str) -> datetime:
    cleaned = raw.strip()
    if cleaned.endswith("Z"):
        cleaned = cleaned[:-1] + "+00:00"
    dt = datetime.fromisoformat(cleaned)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _format_local_summary(dt_utc: datetime) -> str:
    return dt_utc.strftime("%d %b %Y · %I:%M %p UTC")


def _search_places_sync(query: str, lat: float | None, lon: float | None) -> list[dict]:
    google_key = os.getenv("GOOGLE_PLACES_API_KEY", "").strip()
    if google_key:
        params: dict[str, str] = {"query": query, "key": google_key}
        if lat is not None and lon is not None:
            params["location"] = f"{lat},{lon}"
            params["radius"] = "15000"
        url = "https://maps.googleapis.com/maps/api/place/textsearch/json?" + urllib.parse.urlencode(params)
        req = urllib.request.Request(url, headers={"User-Agent": "VynkApp/1.0"})
        with urllib.request.urlopen(req, timeout=6) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        out = []
        for item in (data.get("results") or [])[:8]:
            pid = item.get("place_id") or ""
            name = item.get("name") or query
            addr = item.get("formatted_address") or ""
            loc = (item.get("geometry") or {}).get("location") or {}
            plat = loc.get("lat")
            plon = loc.get("lng")
            maps_url = (
                f"https://www.google.com/maps/search/?api=1&query={urllib.parse.quote(f'{name} {addr}')}"
                + (f"&query_place_id={urllib.parse.quote(pid)}" if pid else "")
            )
            out.append(
                {
                    "provider_place_id": pid or f"g_{abs(hash(name + addr))}",
                    "place_name": name,
                    "formatted_address": addr,
                    "latitude": float(plat) if isinstance(plat, (int, float)) else None,
                    "longitude": float(plon) if isinstance(plon, (int, float)) else None,
                    "maps_url": maps_url,
                    "provider": "google_places",
                }
            )
        if out:
            return out

    # Fallback: OpenStreetMap Nominatim structured search (server-side, zero exposed keys)
    nom_params: dict[str, str] = {
        "q": query,
        "format": "jsonv2",
        "addressdetails": "1",
        "limit": "8",
    }
    if lat is not None and lon is not None:
        nom_params["viewbox"] = f"{lon - 0.35},{lat + 0.35},{lon + 0.35},{lat - 0.35}"
        nom_params["bounded"] = "0"
    nom_url = "https://nominatim.openstreetmap.org/search?" + urllib.parse.urlencode(nom_params)
    req = urllib.request.Request(nom_url, headers={"User-Agent": "VynkApp/1.0 (hello@vynk.app)"})
    with urllib.request.urlopen(req, timeout=6) as resp:
        items = json.loads(resp.read().decode("utf-8"))
    results = []
    for item in items[:8]:
        display = item.get("display_name") or query
        name = item.get("name") or display.split(",")[0].strip()
        rest = ", ".join(part.strip() for part in display.split(",")[1:4]).strip()
        plat = float(item["lat"]) if item.get("lat") is not None else None
        plon = float(item["lon"]) if item.get("lon") is not None else None
        pid = f"osm_{item.get('osm_type', 'n')}_{item.get('osm_id', '')}"
        maps_url = (
            f"https://www.google.com/maps/search/?api=1&query={plat},{plon}"
            if plat is not None and plon is not None
            else f"https://www.google.com/maps/search/?api=1&query={urllib.parse.quote(display)}"
        )
        results.append(
            {
                "provider_place_id": pid,
                "place_name": name,
                "formatted_address": rest or display,
                "latitude": plat,
                "longitude": plon,
                "maps_url": maps_url,
                "provider": "osm",
            }
        )
    return results


def _serialize_date_plan(doc: dict, *, viewer_id: str, feedback_submitted: bool = False) -> dict:
    safety_map = dict(doc.get("safety_settings_by_user") or {})
    my_safety = dict(safety_map.get(viewer_id) or {})
    return {
        "id": str(doc["_id"]),
        "sender_id": doc.get("sender_id", ""),
        "recipient_id": doc.get("recipient_id", ""),
        "status": doc.get("status", "proposed"),
        "place": dict(doc.get("place") or {}),
        "scheduled_at": doc.get("scheduled_at", ""),
        "note": doc.get("note", ""),
        "reschedule_proposal": doc.get("reschedule_proposal"),
        "message_id": doc.get("message_id"),
        "created_at": doc.get("created_at", ""),
        "updated_at": doc.get("updated_at", ""),
        "my_safety": my_safety,
        "my_feedback_submitted": feedback_submitted,
    }


async def _log_event(db, user_id: str, event_name: str, props: dict | None = None) -> None:
    await db.analytics_events.insert_one(
        {
            "user_id": user_id,
            "event_name": event_name,
            "properties": props or {},
            "created_at": now_utc().isoformat(),
        }
    )


def _invite_meta_from_plan(doc: dict) -> dict:
    place = dict(doc.get("place") or {})
    return {
        "type": "date_invite",
        "date_id": str(doc["_id"]),
        "status": doc.get("status", "proposed"),
        "sender_id": doc.get("sender_id", ""),
        "recipient_id": doc.get("recipient_id", ""),
        "place": place,
        "scheduled_at": doc.get("scheduled_at", ""),
        "note": doc.get("note", ""),
        "reschedule_proposal": doc.get("reschedule_proposal"),
    }


@router.get("/places")
async def search_places(
    q: str = Query(min_length=2, max_length=120),
    lat: float | None = Query(default=None, ge=-90, le=90),
    lon: float | None = Query(default=None, ge=-180, le=180),
    user_id: str = Depends(get_current_user_id),
):
    del user_id
    try:
        places = await asyncio.to_thread(_search_places_sync, q.strip(), lat, lon)
        return {"places": places}
    except Exception:
        raise HTTPException(
            status_code=503,
            detail="Place search is unavailable right now — try again or enter the venue name manually.",
        )


@router.post("/plan")
async def create_date_plan(
    payload: DatePlanCreateRequest,
    user_id: str = Depends(get_current_user_id),
):
    if payload.recipient_id == user_id or not ObjectId.is_valid(payload.recipient_id):
        raise HTTPException(status_code=400, detail="Invalid recipient")
    try:
        dt_utc = _parse_iso_utc(payload.scheduled_at)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid scheduled date/time")

    db = get_db()
    sender = await db.users.find_one({"_id": ObjectId(user_id)})
    recipient = await db.users.find_one({"_id": ObjectId(payload.recipient_id)})
    if not sender or not recipient:
        raise HTTPException(status_code=404, detail="User not found")
    if payload.recipient_id in set(sender.get("blocked_users") or []) or user_id in set(
        recipient.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="Cannot plan a date with this user")

    ts = now_utc().isoformat()
    pair = sorted([user_id, payload.recipient_id])
    place_dict = payload.place.model_dump()
    note_clean = payload.note.strip()
    sched_iso = dt_utc.isoformat()

    plan_doc = {
        "match_pair": pair,
        "sender_id": user_id,
        "recipient_id": payload.recipient_id,
        "status": "proposed",
        "place": place_dict,
        "scheduled_at": sched_iso,
        "note": note_clean,
        "reschedule_proposal": None,
        "history": [{"actor_id": user_id, "action": "proposed", "at": ts}],
        "safety_settings_by_user": {},
        "created_at": ts,
        "updated_at": ts,
    }
    res = await db.date_plans.insert_one(plan_doc)
    plan_doc["_id"] = res.inserted_id
    date_id = str(res.inserted_id)

    sender_name = f"{sender.get('first_name', '')} {sender.get('last_name', '')}".strip() or "Someone"
    meta = _invite_meta_from_plan(plan_doc)
    msg_doc = {
        "sender_id": user_id,
        "receiver_id": payload.recipient_id,
        "content": f"Date Invite: {place_dict['place_name']}",
        "timestamp": ts,
        "read": False,
        "reactions": [],
        "meta": meta,
    }
    msg_res = await db.messages.insert_one(msg_doc)
    msg_id = str(msg_res.inserted_id)
    await db.date_plans.update_one(
        {"_id": res.inserted_id},
        {"$set": {"message_id": msg_id}},
    )
    plan_doc["message_id"] = msg_id

    await _log_event(db, user_id, "date_invite_sent", {"date_id": date_id})

    ws_payload = {
        "id": msg_id,
        "sender_id": user_id,
        "receiver_id": payload.recipient_id,
        "content": msg_doc["content"],
        "timestamp": ts,
        "sender_name": sender_name,
        "read": False,
        "reactions": [],
        "meta": meta,
    }
    await ws_manager.send_to_user(payload.recipient_id, {"type": "message", "data": ws_payload})
    notif_ins = await db.notifications.insert_one(
        {
            "user_id": payload.recipient_id,
            "type": "date_invite",
            "title": f"{sender_name} invited you on a date",
            "body": f"{place_dict['place_name']} · {_format_local_summary(dt_utc)}",
            "actor_id": user_id,
            "ref_id": date_id,
            "created_at": ts,
            "read": False,
        }
    )
    try:
        await push_service.send_event(
            recipient_id=payload.recipient_id,
            event_type=PushEventType.DATE_INVITE,
            title=f"{sender_name} invited you on a date",
            body=f"{place_dict['place_name']} · {_format_local_summary(dt_utc)}",
            actor_id=user_id,
            actor_name=sender_name,
            data={
                "type": "date_invite",
                "event_id": str(notif_ins.inserted_id),
                "date_id": date_id,
                "actor_id": user_id,
                "actor_name": sender_name,
            },
            skip_if_foreground_ws=True,
            collapse_tag=f"date_{date_id}",
        )
    except Exception:
        pass

    return {
        "date_plan": _serialize_date_plan(plan_doc, viewer_id=user_id),
        "message": ws_payload,
    }


@router.post("/{date_id}/respond")
async def respond_to_date_plan(
    date_id: str,
    payload: DatePlanRespondRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(date_id):
        raise HTTPException(status_code=404, detail="Date plan not found")
    db = get_db()
    plan = await db.date_plans.find_one({"_id": ObjectId(date_id)})
    if not plan:
        raise HTTPException(status_code=404, detail="Date plan not found")

    participants = {plan.get("sender_id"), plan.get("recipient_id")}
    if user_id not in participants:
        raise HTTPException(status_code=403, detail="Not part of this date")

    other_id = plan["recipient_id"] if plan["sender_id"] == user_id else plan["sender_id"]
    me_doc = await db.users.find_one({"_id": ObjectId(user_id)}, {"blocked_users": 1, "first_name": 1})
    other_doc = await db.users.find_one({"_id": ObjectId(other_id)}, {"blocked_users": 1})
    if not other_doc or other_id in set((me_doc or {}).get("blocked_users") or []) or user_id in set(
        other_doc.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="Date plan unavailable")

    cur_status = plan.get("status", "proposed")
    action = payload.action
    ts = now_utc().isoformat()
    updates: dict = {"updated_at": ts}

    if action == "accept":
        if cur_status == "accepted":
            return {"date_plan": _serialize_date_plan(plan, viewer_id=user_id)}
        if cur_status not in ("proposed", "reschedule_proposed"):
            raise HTTPException(status_code=409, detail=f"Cannot accept a {cur_status} invite")
        if cur_status == "proposed" and user_id != plan.get("recipient_id"):
            raise HTTPException(status_code=403, detail="Only the recipient can accept this invite")
        if cur_status == "reschedule_proposed":
            prop = plan.get("reschedule_proposal") or {}
            if prop.get("proposed_by") == user_id:
                raise HTTPException(status_code=403, detail="Waiting for the other person to respond")
            if prop.get("scheduled_at"):
                updates["scheduled_at"] = prop["scheduled_at"]
            if prop.get("place"):
                updates["place"] = prop["place"]
            if prop.get("note") is not None:
                updates["note"] = prop["note"]
            updates["reschedule_proposal"] = None
        updates["status"] = "accepted"
        await _log_event(db, user_id, "date_invite_accepted", {"date_id": date_id})

    elif action == "accept_reschedule":
        if cur_status != "reschedule_proposed":
            raise HTTPException(status_code=409, detail="No reschedule proposal pending")
        prop = plan.get("reschedule_proposal") or {}
        if prop.get("proposed_by") == user_id:
            raise HTTPException(status_code=403, detail="Waiting for the other person to respond")
        if prop.get("scheduled_at"):
            updates["scheduled_at"] = prop["scheduled_at"]
        if prop.get("place"):
            updates["place"] = prop["place"]
        if prop.get("note") is not None:
            updates["note"] = prop["note"]
        updates["reschedule_proposal"] = None
        updates["status"] = "accepted"
        await _log_event(db, user_id, "date_invite_accepted", {"date_id": date_id})

    elif action == "decline":
        if cur_status not in ("proposed", "reschedule_proposed"):
            raise HTTPException(status_code=409, detail=f"Cannot decline a {cur_status} invite")
        updates["status"] = "declined"
        updates["reschedule_proposal"] = None
        await _log_event(db, user_id, "date_invite_declined", {"date_id": date_id})

    elif action == "propose_reschedule":
        if cur_status not in ("proposed", "accepted", "reschedule_proposed"):
            raise HTTPException(status_code=409, detail="This date can no longer be rescheduled")
        if not payload.scheduled_at:
            raise HTTPException(status_code=400, detail="New date and time are required")
        try:
            new_dt = _parse_iso_utc(payload.scheduled_at)
        except ValueError:
            raise HTTPException(status_code=400, detail="Invalid date or time")
        updates["status"] = "reschedule_proposed"
        updates["reschedule_proposal"] = {
            "proposed_by": user_id,
            "scheduled_at": new_dt.isoformat(),
            "place": payload.place.model_dump() if payload.place else plan.get("place"),
            "note": payload.note.strip() if payload.note is not None else plan.get("note", ""),
        }
        await _log_event(db, user_id, "date_reschedule_proposed", {"date_id": date_id})

    elif action == "cancel":
        if cur_status in ("cancelled", "declined", "completed"):
            raise HTTPException(status_code=409, detail=f"Date is already {cur_status}")
        updates["status"] = "cancelled"
        updates["reschedule_proposal"] = None
        await _log_event(db, user_id, "date_cancelled", {"date_id": date_id})

    updated = await db.date_plans.find_one_and_update(
        {"_id": ObjectId(date_id)},
        {
            "$set": updates,
            "$push": {"history": {"actor_id": user_id, "action": action, "at": ts}},
        },
        return_document=True,
    )
    meta = _invite_meta_from_plan(updated)
    msg_id = updated.get("message_id")
    if msg_id and ObjectId.is_valid(msg_id):
        await db.messages.update_one(
            {"_id": ObjectId(msg_id)},
            {"$set": {"meta": meta}},
        )
        await ws_manager.send_to_user(
            other_id,
            {"type": "message_meta_updated", "message_id": msg_id, "meta": meta},
        )
    await ws_manager.send_to_user(
        other_id,
        {"type": "date_updated", "date_plan": _serialize_date_plan(updated, viewer_id=other_id)},
    )
    my_first = ((me_doc or {}).get("first_name") or "").strip() or "Your match"
    place_label = (updated.get("place") or {}).get("place_name") or "your date"
    event_map = {
        "accept": (PushEventType.DATE_ACCEPTED, f"{my_first} accepted your date!", f"{place_label} · Date's on"),
        "accept_reschedule": (PushEventType.DATE_ACCEPTED, f"{my_first} confirmed the new time!", f"{place_label} · Date's on"),
        "decline": (PushEventType.DATE_DECLINED, "Date plan update", f"{my_first} couldn't make {place_label}"),
        "propose_reschedule": (PushEventType.DATE_RESCHEDULED, f"{my_first} suggested another time", place_label),
        "cancel": (PushEventType.DATE_CANCELLED, "Date plan cancelled", f"{my_first} cancelled the date at {place_label}"),
    }
    if action in event_map:
        pe_type, pe_title, pe_body = event_map[action]
        try:
            await push_service.send_event(
                recipient_id=other_id,
                event_type=pe_type,
                title=pe_title,
                body=pe_body,
                actor_id=user_id,
                actor_name=my_first,
                data={
                    "type": pe_type.value,
                    "event_id": f"date_{date_id}_{action}_{ts}",
                    "date_id": date_id,
                    "actor_id": user_id,
                    "actor_name": my_first,
                },
                skip_if_foreground_ws=True,
                collapse_tag=f"date_{date_id}",
            )
        except Exception:
            pass
    return {"date_plan": _serialize_date_plan(updated, viewer_id=user_id)}


@router.get("/with/{other_user_id}")
async def get_dates_with_user(
    other_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    pair = sorted([user_id, other_user_id])
    docs = await db.date_plans.find({"match_pair": pair}).sort("_id", -1).to_list(length=30)
    date_ids = [str(d["_id"]) for d in docs]
    fb_docs = await db.post_date_feedback.find(
        {"date_id": {"$in": date_ids}, "user_id": user_id}
    ).to_list(length=30)
    fb_set = {f["date_id"] for f in fb_docs}
    return [
        _serialize_date_plan(d, viewer_id=user_id, feedback_submitted=str(d["_id"]) in fb_set)
        for d in docs
    ]


@router.get("/upcoming")
async def get_my_dates(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    docs = await db.date_plans.find(
        {"match_pair": user_id, "status": {"$in": ["proposed", "accepted", "reschedule_proposed", "completed"]}}
    ).sort("scheduled_at", 1).to_list(length=50)
    date_ids = [str(d["_id"]) for d in docs]
    fb_docs = await db.post_date_feedback.find(
        {"date_id": {"$in": date_ids}, "user_id": user_id}
    ).to_list(length=50)
    fb_set = {f["date_id"] for f in fb_docs}

    other_ids = list(
        {
            (d["recipient_id"] if d["sender_id"] == user_id else d["sender_id"])
            for d in docs
        }
    )
    oids = [ObjectId(x) for x in other_ids if ObjectId.is_valid(x)]
    others = await db.users.find({"_id": {"$in": oids}}, {"first_name": 1, "last_name": 1}).to_list(length=50)
    names = {
        str(u["_id"]): f"{u.get('first_name', '')} {u.get('last_name', '')}".strip() or "Your match"
        for u in others
    }

    out = []
    for d in docs:
        oid = d["recipient_id"] if d["sender_id"] == user_id else d["sender_id"]
        serialized = _serialize_date_plan(d, viewer_id=user_id, feedback_submitted=str(d["_id"]) in fb_set)
        serialized["other_user_id"] = oid
        serialized["other_user_name"] = names.get(oid, "Your match")
        out.append(serialized)
    return out


@router.post("/{date_id}/safety-share")
async def record_safety_share(
    date_id: str,
    payload: DateSafetyShareRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(date_id):
        raise HTTPException(status_code=404, detail="Date plan not found")
    db = get_db()
    plan = await db.date_plans.find_one({"_id": ObjectId(date_id), "match_pair": user_id})
    if not plan:
        raise HTTPException(status_code=404, detail="Date plan not found")
    ts = now_utc().isoformat()
    await db.date_plans.update_one(
        {"_id": ObjectId(date_id)},
        {
            "$set": {
                f"safety_settings_by_user.{user_id}.shared_at": ts,
                f"safety_settings_by_user.{user_id}.checkin_after_hours": payload.checkin_after_hours,
            }
        },
    )
    await _log_event(
        db,
        user_id,
        "trusted_share_initiated",
        {"date_id": date_id, "channel": payload.channel},
    )
    return {"status": "recorded"}


@router.post("/{date_id}/safety-checkin")
async def record_safety_checkin(
    date_id: str,
    payload: DateSafetyCheckInRequest,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(date_id):
        raise HTTPException(status_code=404, detail="Date plan not found")
    db = get_db()
    plan = await db.date_plans.find_one({"_id": ObjectId(date_id), "match_pair": user_id})
    if not plan:
        raise HTTPException(status_code=404, detail="Date plan not found")
    ts = now_utc().isoformat()
    await db.date_plans.update_one(
        {"_id": ObjectId(date_id)},
        {
            "$set": {
                f"safety_settings_by_user.{user_id}.checkin_status": payload.status,
                f"safety_settings_by_user.{user_id}.checkin_at": ts,
            }
        },
    )
    await _log_event(
        db,
        user_id,
        "safety_check_completed",
        {"date_id": date_id, "status": payload.status},
    )
    return {"status": payload.status, "recorded_at": ts}


@router.post("/{date_id}/feedback")
async def submit_post_date_feedback(
    date_id: str,
    payload: PostDateFeedbackRequest,
    user_id: str = Depends(get_current_user_id),
):
    """Strictly private post-date feedback; never visible to the other participant."""
    if not ObjectId.is_valid(date_id):
        raise HTTPException(status_code=404, detail="Date plan not found")
    db = get_db()
    plan = await db.date_plans.find_one({"_id": ObjectId(date_id), "match_pair": user_id})
    if not plan:
        raise HTTPException(status_code=404, detail="Date plan not found")
    ts = now_utc().isoformat()
    await db.post_date_feedback.update_one(
        {"date_id": date_id, "user_id": user_id},
        {
            "$set": {
                "date_id": date_id,
                "user_id": user_id,
                "outcome": payload.outcome,
                "updated_at": ts,
            }
        },
        upsert=True,
    )
    if plan.get("status") == "accepted":
        try:
            if _parse_iso_utc(plan["scheduled_at"]) <= now_utc():
                await db.date_plans.update_one(
                    {"_id": ObjectId(date_id)},
                    {"$set": {"status": "completed", "updated_at": ts}},
                )
        except Exception:
            pass
    await _log_event(
        db,
        user_id,
        "post_date_feedback_submitted",
        {"date_id": date_id, "outcome": payload.outcome},
    )
    return {"status": "recorded"}
