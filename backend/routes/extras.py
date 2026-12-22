"""Icebreakers, Analytics, Report, and Compatibility routes."""

import asyncio
import json
import urllib.parse
import urllib.request
import uuid
from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException, Query

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import (
        AnalyticsEventRequest,
        ComplimentRequest,
        FeedbackRequest,
        IcebreakerResponse,
        ReportRequest,
        ReportResponse,
        SwipeAction,
        SwipeStats,
        now_utc,
    )
    from .user import build_match_result, get_current_user_id
    from .ws import ws_manager
    from ..services.compatibility import get_mbti_compatibility, get_top_matches_for_type, get_full_matrix
    from ..services.matching import compute_match
    from ..services.push import PushEventType, push_service
else:
    from database.connection import get_db
    from database.models import (
        AnalyticsEventRequest,
        ComplimentRequest,
        FeedbackRequest,
        IcebreakerResponse,
        ReportRequest,
        ReportResponse,
        SwipeAction,
        SwipeStats,
        now_utc,
    )
    from routes.user import build_match_result, get_current_user_id
    from routes.ws import ws_manager
    from services.compatibility import get_mbti_compatibility, get_top_matches_for_type, get_full_matrix
    from services.matching import compute_match
    from services.push import PushEventType, push_service

router = APIRouter(prefix="/api/extras", tags=["extras"])


# ── Dynamic Icebreakers ──

@router.get("/icebreakers/{match_user_id}", response_model=IcebreakerResponse)
async def generate_icebreakers(
    match_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if not ObjectId.is_valid(match_user_id):
        raise HTTPException(status_code=404, detail="User not found")
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    other = await db.users.find_one({"_id": ObjectId(match_user_id)})

    if not me or not other:
        raise HTTPException(status_code=404, detail="User not found")
    if match_user_id in set(me.get("blocked_users") or []) or user_id in set(
        other.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="Icebreakers unavailable for this user")

    my_mbti = me.get("mbti", "ENFP")
    their_mbti = other.get("mbti", "ENFP")
    my_interests = set(i.lower() for i in me.get("interests", []))
    their_interests = set(i.lower() for i in other.get("interests", []))
    shared = sorted(my_interests & their_interests)
    other_name = f"{other.get('first_name', '')}".strip() or "them"

    icebreakers = []

    # Interest-based
    if shared:
        icebreakers.append(
            f"You both love {shared[0]} — what's your go-to {shared[0]} recommendation?"
        )
        if len(shared) > 1:
            icebreakers.append(
                f"Would you rather: a perfect {shared[0]} day or a perfect {shared[1]} day?"
            )

    # MBTI-based
    compat = get_mbti_compatibility(my_mbti, their_mbti)
    if compat >= 85:
        icebreakers.append(
            f"Fun fact: {my_mbti} and {their_mbti} are one of the top cognitive function matches! What's the most {their_mbti} thing you've done lately?"
        )
    elif compat >= 70:
        icebreakers.append(
            f"As a {their_mbti}, do you think you're more {their_mbti[2]} (the {_axis_name(their_mbti[2])}) or is there a secret other side?"
        )

    # Personality prompts
    icebreakers.extend([
        f"If we went on a date right now, would you plan it or wing it? (asking because {their_mbti}s are known for {'planning' if their_mbti[3] == 'J' else 'spontaneity'})",
        f"What's the most {_energy_word(their_mbti)} thing about your week so far?",
        f"Hot take: {my_mbti}s and {their_mbti}s {'balance each other out perfectly' if my_mbti[0] != their_mbti[0] else 'get each other on a deep level'}. Agree?",
    ])

    context = f"Generated for {my_mbti} → {their_mbti} (compatibility: {compat}%)"
    if shared:
        context += f", shared interests: {', '.join(shared)}"

    return IcebreakerResponse(
        icebreakers=icebreakers[:5],
        context=context,
    )


def _axis_name(letter: str) -> str:
    return {
        "E": "Extravert", "I": "Introvert",
        "N": "Intuitive", "S": "Sensor",
        "T": "Thinker", "F": "Feeler",
        "J": "Judger", "P": "Perceiver",
    }.get(letter, letter)


def _energy_word(mbti: str) -> str:
    if mbti[0] == "E":
        return "exciting"
    return "meaningful"


# ── Swipe Analytics ──

@router.post("/swipe")
async def record_swipe(
    payload: SwipeAction,
    user_id: str = Depends(get_current_user_id),
):
    if payload.target_user_id == user_id or not ObjectId.is_valid(payload.target_user_id):
        raise HTTPException(status_code=400, detail="Invalid swipe target")
    db = get_db()
    me_check = await db.users.find_one({"_id": ObjectId(user_id)}, {"blocked_users": 1})
    target_check = await db.users.find_one(
        {"_id": ObjectId(payload.target_user_id)}, {"blocked_users": 1}
    )
    if not target_check:
        raise HTTPException(status_code=404, detail="Target user not found")
    if payload.target_user_id in set((me_check or {}).get("blocked_users") or []) or user_id in set(
        target_check.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="Action unavailable for this user")
    ts = now_utc().isoformat()
    doc = {
        "user_id": user_id,
        "target_user_id": payload.target_user_id,
        "action": payload.action,
        "timestamp": ts,
    }
    await db.swipe_actions.insert_one(doc)

    is_match = False
    if payload.action in ("like", "super") and payload.target_user_id != user_id:
        me = (
            await db.users.find_one(
                {"_id": ObjectId(user_id)},
                {"first_name": 1, "last_name": 1, "username": 1, "mbti": 1, "photo_version": 1},
            )
            if ObjectId.is_valid(user_id)
            else None
        )
        target = (
            await db.users.find_one(
                {"_id": ObjectId(payload.target_user_id)},
                {"first_name": 1, "last_name": 1, "username": 1, "mbti": 1, "photo_version": 1},
            )
            if ObjectId.is_valid(payload.target_user_id)
            else None
        )
        me_name = (
            f"{me.get('first_name', '')} {me.get('last_name', '')}".strip()
            if me
            else ""
        ) or (me.get("username") if me else None) or "Someone"
        target_name = (
            f"{target.get('first_name', '')} {target.get('last_name', '')}".strip()
            if target
            else ""
        ) or (target.get("username") if target else None) or "Someone"

        reverse_like = await db.swipe_actions.find_one(
            {
                "user_id": payload.target_user_id,
                "target_user_id": user_id,
                "action": {"$in": ["like", "super"]},
            }
        )
        if reverse_like:
            is_match = True
            pair = sorted([user_id, payload.target_user_id])
            await db.matches.update_one(
                {"users": pair},
                {"$setOnInsert": {"users": pair, "created_at": ts}},
                upsert=True,
            )
            notif_target = {
                "user_id": payload.target_user_id,
                "type": "match",
                "title": "It's a Match!",
                "body": f"You and {me_name} liked each other.",
                "actor_id": user_id,
                "ref_id": user_id,
                "created_at": ts,
                "read": False,
            }
            notif_me = {
                "user_id": user_id,
                "type": "match",
                "title": "It's a Match!",
                "body": f"You and {target_name} liked each other.",
                "actor_id": payload.target_user_id,
                "ref_id": payload.target_user_id,
                "created_at": ts,
                "read": False,
            }
            res_many = await db.notifications.insert_many([notif_target, notif_me])
            await ws_manager.send_to_user(
                payload.target_user_id,
                {
                    "type": "notification",
                    "data": {
                        "id": str(res_many.inserted_ids[0]),
                        "type": "match",
                        "title": notif_target["title"],
                        "body": notif_target["body"],
                        "actor_id": user_id,
                        "actor_name": me_name,
                        "actor_username": me.get("username") if me else None,
                        "actor_mbti": (me.get("mbti") or "") if me else "",
                        "actor_photo_version": me.get("photo_version") if me else None,
                        "ref_id": user_id,
                        "created_at": ts,
                        "read": False,
                    },
                },
            )
            await ws_manager.send_to_user(
                user_id,
                {
                    "type": "notification",
                    "data": {
                        "id": str(res_many.inserted_ids[1]),
                        "type": "match",
                        "title": notif_me["title"],
                        "body": notif_me["body"],
                        "actor_id": payload.target_user_id,
                        "actor_name": target_name,
                        "actor_username": target.get("username") if target else None,
                        "actor_mbti": (target.get("mbti") or "") if target else "",
                        "actor_photo_version": target.get("photo_version") if target else None,
                        "ref_id": payload.target_user_id,
                        "created_at": ts,
                        "read": False,
                    },
                },
            )
            try:
                await push_service.send_event(
                    recipient_id=payload.target_user_id,
                    event_type=PushEventType.MATCH,
                    title=notif_target["title"],
                    body=notif_target["body"],
                    actor_id=user_id,
                    actor_name=me_name,
                    data={
                        "type": "match",
                        "event_id": str(res_many.inserted_ids[0]),
                        "actor_id": user_id,
                        "actor_name": me_name,
                        "actor_username": (me.get("username") or "") if me else "",
                        "actor_mbti": (me.get("mbti") or "") if me else "",
                        "actor_photo_version": (me.get("photo_version") or "") if me else "",
                    },
                    skip_if_foreground_ws=True,
                    collapse_tag=f"match_{user_id}",
                )
            except Exception:
                pass
        else:
            notif_type = "super_like" if payload.action == "super" else "like"
            existing_unread = await db.notifications.find_one(
                {
                    "user_id": payload.target_user_id,
                    "type": notif_type,
                    "actor_id": user_id,
                    "read": False,
                },
                {"_id": 1},
            )
            if not existing_unread:
                notif_doc = {
                    "user_id": payload.target_user_id,
                    "type": notif_type,
                    "title": "New Super Like!" if payload.action == "super" else "Someone Likes You",
                    "body": (
                        f"{me_name} super-liked your profile."
                        if payload.action == "super"
                        else f"{me_name} liked your profile."
                    ),
                    "actor_id": user_id,
                    "ref_id": user_id,
                    "created_at": ts,
                    "read": False,
                }
                ins = await db.notifications.insert_one(notif_doc)
                await ws_manager.send_to_user(
                    payload.target_user_id,
                    {
                        "type": "notification",
                        "data": {
                            "id": str(ins.inserted_id),
                            "type": notif_type,
                            "title": notif_doc["title"],
                            "body": notif_doc["body"],
                            "actor_id": user_id,
                            "actor_name": me_name,
                            "actor_username": me.get("username") if me else None,
                            "actor_mbti": (me.get("mbti") or "") if me else "",
                            "actor_photo_version": me.get("photo_version") if me else None,
                            "ref_id": user_id,
                            "created_at": ts,
                            "read": False,
                        },
                    },
                )
                try:
                    await push_service.send_event(
                        recipient_id=payload.target_user_id,
                        event_type=(
                            PushEventType.SUPER_LIKE
                            if payload.action == "super"
                            else PushEventType.LIKE
                        ),
                        title=notif_doc["title"],
                        body=notif_doc["body"],
                        actor_id=user_id,
                        actor_name=me_name,
                        data={
                            "type": notif_type,
                            "event_id": str(ins.inserted_id),
                            "actor_id": user_id,
                            "actor_name": me_name,
                            "actor_username": (me.get("username") or "") if me else "",
                            "actor_mbti": (me.get("mbti") or "") if me else "",
                            "actor_photo_version": (me.get("photo_version") or "") if me else "",
                        },
                        skip_if_foreground_ws=True,
                        collapse_tag=f"like_{user_id}",
                    )
                except Exception:
                    pass

    return {"status": "recorded", "matched": is_match}


@router.delete("/swipe/{target_user_id}")
async def undo_swipe(
    target_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    """Undo the latest swipe action on target_user_id (Discover rewind)."""
    db = get_db()
    latest = await db.swipe_actions.find_one(
        {"user_id": user_id, "target_user_id": target_user_id},
        sort=[("_id", -1)],
    )
    if latest:
        await db.swipe_actions.delete_one({"_id": latest["_id"]})
        if latest.get("action") in ("like", "super"):
            await db.notifications.delete_many(
                {
                    "user_id": target_user_id,
                    "actor_id": user_id,
                    "type": {"$in": ["like", "super_like"]},
                    "read": False,
                }
            )
    return {"status": "undone"}


@router.get("/likes-received", response_model=list[dict])
async def likes_received(user_id: str = Depends(get_current_user_id)):
    """Return real users who liked or super-liked the current user."""
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    if not me:
        raise HTTPException(status_code=404, detail="User not found")

    blocked_ids = set(me.get("blocked_users", []))

    # Incoming likes newest first
    incoming_cursor = db.swipe_actions.find(
        {"target_user_id": user_id, "action": {"$in": ["like", "super"]}}
    ).sort("_id", -1)
    incoming_swipes = await incoming_cursor.to_list(length=200)

    latest_by_sender: dict[str, dict] = {}
    for s in incoming_swipes:
        sid = s.get("user_id", "")
        if sid and sid != user_id and sid not in blocked_ids and sid not in latest_by_sender:
            latest_by_sender[sid] = s

    if not latest_by_sender:
        return []

    # Check my own swipes so we know who I already liked back (mutual match) or passed
    my_swipes_cursor = db.swipe_actions.find(
        {"user_id": user_id, "target_user_id": {"$in": list(latest_by_sender.keys())}}
    ).sort("_id", -1)
    my_swipes = await my_swipes_cursor.to_list(length=200)
    my_latest_action: dict[str, str] = {}
    for s in my_swipes:
        tid = s.get("target_user_id", "")
        if tid and tid not in my_latest_action:
            my_latest_action[tid] = s.get("action", "")

    sender_oids = [ObjectId(sid) for sid in latest_by_sender if ObjectId.is_valid(sid)]
    senders = await db.users.find({"_id": {"$in": sender_oids}}).to_list(length=len(sender_oids))
    senders_by_id = {str(u["_id"]): u for u in senders}

    results = []
    for sid, swipe in latest_by_sender.items():
        if my_latest_action.get(sid) == "pass":
            continue
        other = senders_by_id.get(sid)
        if not other:
            continue
        built = build_match_result(me, other).model_dump()
        built["action"] = swipe.get("action", "like")
        built["timestamp"] = swipe.get("timestamp", "")
        built["is_match"] = my_latest_action.get(sid) in ("like", "super")
        results.append(built)

    return results


@router.post("/save/{target_user_id}")
async def save_profile(
    target_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if target_user_id == user_id or not ObjectId.is_valid(target_user_id):
        raise HTTPException(status_code=400, detail="Invalid profile")
    db = get_db()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$addToSet": {"saved_profiles": target_user_id}},
    )
    return {"status": "saved"}


@router.delete("/save/{target_user_id}")
async def unsave_profile(
    target_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$pull": {"saved_profiles": target_user_id}},
    )
    return {"status": "unsaved"}


@router.get("/saved")
async def list_saved_profiles(user_id: str = Depends(get_current_user_id)):
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    if not me:
        raise HTTPException(status_code=404, detail="User not found")
    saved_ids = [sid for sid in me.get("saved_profiles", []) if ObjectId.is_valid(sid)]
    if not saved_ids:
        return []
    docs = await db.users.find(
        {"_id": {"$in": [ObjectId(s) for s in saved_ids]}}
    ).to_list(length=len(saved_ids))
    return [build_match_result(me, u).model_dump() for u in docs]


@router.get("/passed")
async def list_passed_profiles(user_id: str = Depends(get_current_user_id)):
    """Return profiles the user previously passed on (latest swipe was 'pass')."""
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    if not me:
        raise HTTPException(status_code=404, detail="User not found")
    swipes = await db.swipe_actions.find({"user_id": user_id}).sort("_id", -1).to_list(length=300)
    latest_action: dict[str, str] = {}
    for s in swipes:
        tid = s.get("target_user_id", "")
        if tid and tid not in latest_action:
            latest_action[tid] = s.get("action", "")
    passed_ids = [tid for tid, act in latest_action.items() if act == "pass" and ObjectId.is_valid(tid)]
    if not passed_ids:
        return []
    docs = await db.users.find(
        {"_id": {"$in": [ObjectId(pid) for pid in passed_ids[:40]]}}
    ).to_list(length=40)
    return [build_match_result(me, u).model_dump() for u in docs]


@router.get("/analytics", response_model=SwipeStats)
async def swipe_analytics(user_id: str = Depends(get_current_user_id)):
    db = get_db()

    cursor = db.swipe_actions.find({"user_id": user_id}).sort("timestamp", -1)
    actions = await cursor.to_list(length=1000)

    likes = sum(1 for a in actions if a["action"] == "like")
    passes = sum(1 for a in actions if a["action"] == "pass")
    supers = sum(1 for a in actions if a["action"] == "super")
    total = len(actions)

    # Find top matched MBTI type & average compatibility across likes
    me_doc = (
        await db.users.find_one({"_id": ObjectId(user_id)}, {"mbti": 1})
        if ObjectId.is_valid(user_id)
        else None
    )
    me_mbti = (me_doc or {}).get("mbti") or ""
    target_ids = [a["target_user_id"] for a in actions if a["action"] in ("like", "super")]
    mbti_counts: dict[str, int] = {}
    compat_scores: list[float] = []
    for tid in target_ids[:50]:
        try:
            user = await db.users.find_one({"_id": ObjectId(tid)}, {"mbti": 1})
            if user and user.get("mbti"):
                their_mbti = user["mbti"]
                mbti_counts[their_mbti] = mbti_counts.get(their_mbti, 0) + 1
                if me_mbti:
                    compat_scores.append(float(get_mbti_compatibility(me_mbti, their_mbti)))
        except Exception:
            pass

    top_type = max(mbti_counts, key=mbti_counts.get) if mbti_counts else ""
    avg_compat = round(sum(compat_scores) / len(compat_scores), 1) if compat_scores else 0.0

    # Build recent history
    history = []
    for a in actions[:20]:
        try:
            target = await db.users.find_one({"_id": ObjectId(a["target_user_id"])})
            name = "Unknown"
            if target:
                name = f"{target.get('first_name', '')} {target.get('last_name', '')}".strip()
            history.append({
                "name": name,
                "action": a["action"],
                "timestamp": a["timestamp"],
            })
        except Exception:
            pass

    return SwipeStats(
        total_swipes=total,
        likes=likes,
        passes=passes,
        super_likes=supers,
        like_rate=round(likes / max(total, 1) * 100, 1),
        top_match_type=top_type,
        avg_compatibility=avg_compat,
        swipe_history=history,
    )


# ── Report / Block ──

@router.post("/report", response_model=ReportResponse)
async def report_user(
    payload: ReportRequest,
    user_id: str = Depends(get_current_user_id),
):
    if payload.reported_user_id == user_id or not ObjectId.is_valid(payload.reported_user_id):
        raise HTTPException(status_code=400, detail="Invalid reported user")
    db = get_db()
    doc = {
        "reporter_id": user_id,
        "reported_user_id": payload.reported_user_id,
        "reason": payload.reason,
        "timestamp": now_utc().isoformat(),
        "status": "pending",
    }
    result = await db.reports.insert_one(doc)

    return ReportResponse(
        message="Report submitted. Our team will review it within 24 hours.",
        report_id=str(result.inserted_id),
    )


@router.post("/block/{target_user_id}")
async def block_user(
    target_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    if target_user_id == user_id or not ObjectId.is_valid(target_user_id):
        raise HTTPException(status_code=400, detail="Invalid block target")
    db = get_db()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$addToSet": {"blocked_users": target_user_id}},
    )
    pair = sorted([user_id, target_user_id])
    await db.date_plans.update_many(
        {"match_pair": pair, "status": {"$in": ["proposed", "accepted", "reschedule_proposed"]}},
        {"$set": {"status": "cancelled", "updated_at": now_utc().isoformat()}},
    )
    return {"message": "User blocked successfully"}


@router.get("/blocked", response_model=list[dict])
async def list_blocked_users(user_id: str = Depends(get_current_user_id)):
    """Return profiles blocked by the authenticated user so they can unblock them."""
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    if not me:
        raise HTTPException(status_code=404, detail="User not found")
    blocked_ids = [
        bid for bid in (me.get("blocked_users") or []) if ObjectId.is_valid(bid)
    ]
    if not blocked_ids:
        return []
    docs = await db.users.find(
        {"_id": {"$in": [ObjectId(bid) for bid in blocked_ids]}}
    ).to_list(length=len(blocked_ids))
    return [build_match_result(me, u).model_dump() for u in docs]


@router.delete("/block/{target_user_id}")
async def unblock_user(
    target_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    await db.users.update_one(
        {"_id": ObjectId(user_id)},
        {"$pull": {"blocked_users": target_user_id}},
    )
    return {"message": "User unblocked"}


# ── Compatibility Matrix API ──

_ALLOWED_PRODUCT_EVENTS = {
    "profile_preview_opened",
    "date_planner_opened",
    "date_invite_sent",
    "date_invite_accepted",
    "date_invite_declined",
    "date_reschedule_proposed",
    "date_cancelled",
    "date_calendar_added",
    "trusted_share_initiated",
    "safety_check_completed",
    "post_date_feedback_submitted",
    "core_tour_completed",
    "core_tour_skipped",
    "contextual_tip_seen",
}


@router.post("/events")
async def record_product_event(
    payload: AnalyticsEventRequest,
    user_id: str = Depends(get_current_user_id),
):
    name = payload.event_name.strip().lower()
    if name not in _ALLOWED_PRODUCT_EVENTS:
        raise HTTPException(status_code=400, detail="Unsupported analytics event")
    safe_props = {
        str(k)[:32]: str(v)[:80]
        for k, v in (payload.properties or {}).items()
        if str(k)[:32] in {"source", "step", "channel", "outcome", "status", "tip"}
    }
    db = get_db()
    await db.analytics_events.insert_one(
        {
            "user_id": user_id,
            "event_name": name,
            "properties": safe_props,
            "created_at": now_utc().isoformat(),
        }
    )
    return {"status": "recorded"}


@router.get("/compatibility-matrix")
async def compatibility_matrix():
    """Return the full 16×16 MBTI compatibility matrix."""
    return get_full_matrix()


@router.get("/compatibility/{type_a}/{type_b}")
async def compatibility_score(type_a: str, type_b: str):
    """Get compatibility between two MBTI types."""
    score = get_mbti_compatibility(type_a, type_b)
    return {
        "type_a": type_a.upper(),
        "type_b": type_b.upper(),
        "score": score,
    }


@router.get("/top-matches/{mbti_type}")
async def top_matches(mbti_type: str, top_n: int = 5):
    """Get top N most compatible types for a given MBTI type."""
    matches = get_top_matches_for_type(mbti_type, top_n)
    return [{"type": t, "score": s} for t, s in matches]


# ── Supabase Waitlist Endpoints ──

@router.post("/waitlist")
async def add_to_waitlist(payload: dict):
    """Add a student email to the Supabase waitlist."""
    email = payload.get("email")
    if not email or "@" not in email:
        raise HTTPException(status_code=400, detail="Invalid email address")
    
    campus_domain = payload.get("campus_domain") or email.split("@")[1]
    
    if __package__ and __package__.startswith("backend"):
        from ..database.supabase_client import insert_waitlist_entry
    else:
        from database.supabase_client import insert_waitlist_entry
        
    res = await insert_waitlist_entry(email, campus_domain)
    return res


@router.post("/feedback")
async def submit_feedback(
    payload: FeedbackRequest,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    await db.feedback.insert_one(
        {
            "user_id": user_id,
            "category": payload.category.strip(),
            "message": payload.message.strip(),
            "created_at": now_utc().isoformat(),
        }
    )
    return {"status": "received", "message": "Thanks for your feedback!"}


@router.post("/compliment")
async def send_compliment(
    payload: ComplimentRequest,
    user_id: str = Depends(get_current_user_id),
):
    if payload.target_user_id == user_id or not ObjectId.is_valid(payload.target_user_id):
        raise HTTPException(status_code=400, detail="Invalid target user")
    db = get_db()
    me = await db.users.find_one({"_id": ObjectId(user_id)})
    other = await db.users.find_one({"_id": ObjectId(payload.target_user_id)})
    if not me or not other:
        raise HTTPException(status_code=404, detail="User not found")
    if payload.target_user_id in set(me.get("blocked_users") or []) or user_id in set(
        other.get("blocked_users") or []
    ):
        raise HTTPException(status_code=403, detail="Compliment unavailable for this user")

    ts = now_utc().isoformat()
    await db.swipe_actions.insert_one(
        {
            "user_id": user_id,
            "target_user_id": payload.target_user_id,
            "action": "like",
            "timestamp": ts,
        }
    )
    target_desc = f"your {payload.target_type}"
    if payload.target_label.strip():
        target_desc = f'"{payload.target_label.strip()}"'
    content = f"💬 Compliment on {target_desc}: {payload.comment.strip()}"

    msg_doc = {
        "sender_id": user_id,
        "receiver_id": payload.target_user_id,
        "content": content,
        "timestamp": ts,
        "read": False,
        "reactions": [],
        "edited": False,
        "pinned": False,
        "view_once": False,
        "viewed_once": False,
        "meta": {
            "type": "compliment",
            "target_type": payload.target_type,
            "target_label": payload.target_label.strip(),
        },
    }
    res = await db.messages.insert_one(msg_doc)
    me_name = f"{me.get('first_name', '')} {me.get('last_name', '')}".strip() or "Someone"
    await ws_manager.send_to_user(
        payload.target_user_id,
        {
            "type": "message",
            "data": {
                "id": str(res.inserted_id),
                "sender_id": user_id,
                "receiver_id": payload.target_user_id,
                "content": content,
                "timestamp": ts,
                "sender_name": me_name,
                "read": False,
                "reactions": [],
                "meta": msg_doc["meta"],
            },
        },
    )
    try:
        await push_service.send_event(
            recipient_id=payload.target_user_id,
            event_type=PushEventType.COMPLIMENT,
            title=f"Compliment from {me_name}",
            body=payload.comment.strip()[:120],
            actor_id=user_id,
            actor_name=me_name,
            data={
                "type": "compliment",
                "event_id": str(res.inserted_id),
                "message_id": str(res.inserted_id),
                "actor_id": user_id,
                "actor_name": me_name,
                "actor_username": me.get("username") or "",
                "actor_mbti": me.get("mbti") or "",
                "actor_photo_version": me.get("photo_version") or "",
            },
            skip_if_foreground_ws=True,
            collapse_tag=f"chat_{user_id}",
        )
    except Exception:
        pass
    return {"status": "sent", "message_id": str(res.inserted_id)}


@router.get("/legal")
async def get_legal_documents():
    """Return Vynk's Terms of Service, Privacy Policy, Community Guidelines, and Data Notices."""
    return {
        "version": "2026-01",
        "effective_date": "2026-01-01",
        "privacy_contact": "privacy@vynk.app",
        "safety_contact": "safety@vynk.app",
        "documents": [
            {
                "id": "terms",
                "title": "Terms of Service",
                "summary": "Eligibility (18+), acceptable use, user content license, and account termination rules.",
                "body": (
                    "1. Eligibility (18+ Only): You must be at least 18 years old and legally able to form a binding contract to register or use Vynk. "
                    "Accounts created by or misrepresenting minors are permanently terminated immediately.\n\n"
                    "2. Account Integrity & Conduct: You agree to provide accurate profile details and never impersonate others, scrape user data, "
                    "solicit commercial services, send spam, or harass, threaten, or stalk any member.\n\n"
                    "3. User Content & Moderation: You retain ownership of photos, voice prompts, and messages you upload, and grant Vynk a limited license "
                    "to host and display them to potential matches. Vynk maintains a zero-tolerance policy for hate speech, non-consensual explicit imagery, "
                    "scams, and child sexual abuse or exploitation (CSAE). Violators are banned and reported where required by law.\n\n"
                    "4. Safety & Offline Meetings: Vynk does not perform criminal background checks. Use the in-app Trusted Contact Date Check-in, "
                    "meet in public places, and exercise personal judgment when meeting matches.\n\n"
                    "5. Termination & Disputes: You may delete your account anytime in Profile -> Hold to Delete Account, which permanently purges your profile, "
                    "photos, voice bios, and conversations."
                ),
            },
            {
                "id": "privacy",
                "title": "Privacy Policy (GDPR / DPDP / CCPA)",
                "summary": "What data we collect, why we process it, voice/media handling, and your data rights.",
                "body": (
                    "1. Data We Collect: Account credentials (hashed password, email, @username), profile details (name, age, bio, photos, optional voice intro, "
                    "MBTI personality responses, preferences), matches/swipes, and messages you send.\n\n"
                    "2. Ephemeral Calls & Disappearing Media: Voice and video calls use peer-to-peer WebRTC signaling; Vynk does not record call audio or video. "
                    "View-once photos are deleted upon viewing, and disappearing chat timers purge messages automatically upon expiration.\n\n"
                    "3. Privacy Controls You Own: In Profile -> Privacy & Discovery you can toggle Online Status, Read Receipts, Voice/Video Call availability, "
                    "Incognito Pause, and Hide Known @usernames at any time.\n\n"
                    "4. No Sale of Personal Data: Vynk never sells your personal data or personality profile to data brokers or third-party advertisers.\n\n"
                    "5. Your Legal Rights (Access, Portability & Erasure): Under GDPR, India DPDP Act 2023, and CCPA you may export a full JSON copy of your "
                    "personal data (Profile -> Legal & Data -> Download My Data), correct details, or permanently erase your entire account anytime. "
                    "Contact privacy@vynk.app for formal requests."
                ),
            },
            {
                "id": "safety",
                "title": "Community & Child Safety Standards",
                "summary": "Zero-tolerance moderation, CSAE prevention, blocking, reporting, and safe meetup standards.",
                "body": (
                    "• Strictly 18+: Any profile suspected of belonging to a minor must be reported immediately via chat options -> Report User or safety@vynk.app.\n"
                    "• Consent & Respect: Respect boundaries in chats and calls. Unwanted sexual messages, coercion, extortion, or financial scams result in immediate ban.\n"
                    "• Block & Report SLAs: Blocking a user hides both profiles instantly. Submitted reports are reviewed within 24 hours.\n"
                    "• Safe Dating Checklist: Tell a Trusted Contact before meeting, arrange your own transport, and keep personal financial information private."
                ),
            },
            {
                "id": "cookies",
                "title": "Local Storage & Cookie Notice",
                "summary": "Strictly necessary session tokens, notification alerts, theme, and local draft storage.",
                "body": (
                    "Vynk uses strictly necessary local storage (SharedPreferences / Web localStorage) for your authentication token, Light/Dark theme selection, "
                    "notification quiet-hours settings, trusted safety check-in reminders, and unsent chat message drafts. "
                    "No third-party cross-site advertising trackers are used."
                ),
            },
        ],
    }


@router.get("/waitlist/count")
async def waitlist_count():
    """Get total count of waitlist signups."""
    if __package__ and __package__.startswith("backend"):
        from ..database.supabase_client import fetch_waitlist_count
    else:
        from database.supabase_client import fetch_waitlist_count
        
    count = await fetch_waitlist_count()
    return {"count": count}


_ANTHEM_PREVIEW_CACHE: dict[str, dict] = {}


def _fetch_itunes_preview(term: str) -> dict:
    url = (
        "https://itunes.apple.com/search?term="
        + urllib.parse.quote(term)
        + "&media=music&entity=song&limit=1"
    )
    req = urllib.request.Request(url, headers={"User-Agent": "VynkApp/1.0"})
    with urllib.request.urlopen(req, timeout=5) as resp:
        data = json.loads(resp.read().decode("utf-8"))
    results = data.get("results") or []
    if not results:
        return {"found": False, "query": term}
    item = results[0]
    return {
        "found": True,
        "query": term,
        "track_name": item.get("trackName") or term,
        "artist_name": item.get("artistName") or "",
        "artwork_url": item.get("artworkUrl100") or "",
        "preview_url": item.get("previewUrl") or "",
        "external_url": item.get("trackViewUrl") or "",
    }


@router.get("/anthem-preview")
async def anthem_preview(q: str = Query(min_length=2, max_length=120)):
    """Resolve a 30-second playable music preview for a user's favorite anthem."""
    clean = q.strip()
    cache_key = clean.lower()
    if cache_key in _ANTHEM_PREVIEW_CACHE:
        return _ANTHEM_PREVIEW_CACHE[cache_key]
    try:
        res = await asyncio.to_thread(_fetch_itunes_preview, clean)
    except Exception:
        return {"found": False, "query": clean}
    if len(_ANTHEM_PREVIEW_CACHE) > 300:
        _ANTHEM_PREVIEW_CACHE.clear()
    if res.get("found"):
        _ANTHEM_PREVIEW_CACHE[cache_key] = res
    return res


