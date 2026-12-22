from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException, Query

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import MatchResult, now_utc
    from .user import build_match_result, get_current_user_id
else:
    from database.connection import get_db
    from database.models import MatchResult, now_utc
    from routes.user import build_match_result, get_current_user_id

router = APIRouter(prefix="/api/matches", tags=["matches"])

MBTI_GROUP_LETTERS = {
    "Analysts": {"INTJ", "INTP", "ENTJ", "ENTP"},
    "Diplomats": {"INFJ", "INFP", "ENFJ", "ENFP"},
    "Sentinels": {"ISTJ", "ISFJ", "ESTJ", "ESFJ"},
    "Explorers": {"ISTP", "ISFP", "ESTP", "ESFP"},
}


@router.get("/find", response_model=list[MatchResult])
async def find_matches(
    limit: int = Query(default=20, ge=1, le=50),
    interest: str | None = Query(default=None),
    mbti_group: str | None = Query(default=None),
    mood: str | None = Query(default=None),
    intent: str | None = Query(default=None),
    city: str | None = Query(default=None),
    active_only: bool = Query(default=False),
    max_distance_km: int | None = Query(default=None, ge=5, le=2000),
    nearby_only: bool = Query(default=False),
    include_swiped: bool = Query(default=False),
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not current_user:
        raise HTTPException(status_code=404, detail="User not found")
    if not current_user.get("mbti"):
        raise HTTPException(status_code=400, detail="Complete onboarding first")

    blocked_ids = {
        ObjectId(bid) for bid in current_user.get("blocked_users", []) if ObjectId.is_valid(bid)
    }
    swiped_docs = await db.swipe_actions.find(
        {"user_id": user_id},
        {"target_user_id": 1},
    ).to_list(length=2000)
    swiped_ids = {
        ObjectId(s["target_user_id"])
        for s in swiped_docs
        if ObjectId.is_valid(s.get("target_user_id", ""))
    }
    match_docs = await db.matches.find({"users": user_id}, {"users": 1}).to_list(length=500)
    mutual_ids = {
        ObjectId(other)
        for doc in match_docs
        for other in (doc.get("users") or [])
        if other != user_id and ObjectId.is_valid(other)
    }

    pref_gender = (current_user.get("preferred_gender") or "").strip()
    min_age = int(current_user.get("min_age", 18) or 18)
    max_age = int(current_user.get("max_age", 99) or 99)
    only_real_photos = bool(current_user.get("only_real_photos", False))

    def _build_query(exclude_oids: list[ObjectId]) -> dict:
        q: dict = {
            "_id": {"$nin": exclude_oids},
            "mbti": {"$ne": None},
            "is_paused": {"$ne": True},
        }
        if pref_gender and pref_gender.lower() not in ("everyone", "all", "any"):
            q["gender"] = pref_gender
        if only_real_photos:
            q["photo_version"] = {"$ne": None}
        if mbti_group and mbti_group in MBTI_GROUP_LETTERS:
            q["mbti"] = {"$in": list(MBTI_GROUP_LETTERS[mbti_group])}
        return q

    # Batch message counts with current user for Blind Vibe Mode unlock threshold
    msg_counts: dict[str, int] = {}
    msg_cursor = db.messages.find(
        {"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]},
        {"sender_id": 1, "receiver_id": 1},
    ).limit(1000)
    async for m in msg_cursor:
        other_id = m["receiver_id"] if m["sender_id"] == user_id else m["sender_id"]
        msg_counts[other_id] = msg_counts.get(other_id, 0) + 1

    interest_lower = (interest or "").strip().lower()
    mood_lower = (mood or "").strip().lower()
    intent_lower = (intent or "").strip().lower()
    city_lower = (city or "").strip().lower()
    my_hidden = {h.lower() for h in (current_user.get("hidden_usernames") or [])}
    my_username = (current_user.get("username") or "").lower()

    effective_max_dist = max_distance_km or (
        int(current_user.get("max_distance_km", 100) or 100) if nearby_only else None
    )

    now_iso = now_utc().isoformat()
    my_dealbreakers = dict(current_user.get("dealbreakers") or {})

    def _dealbreaker_eval(candidate: dict) -> tuple[bool, int]:
        """Return (is_eligible, preference_bonus) using private viewer dealbreakers."""
        if not my_dealbreakers:
            return True, 0
        cand_vals = dict(candidate.get("values_lifestyle") or {})
        bonus = 0
        for key, rule in my_dealbreakers.items():
            if not isinstance(rule, dict):
                continue
            mode = rule.get("mode", "ignore")
            allowed = {str(x).lower() for x in (rule.get("values") or [])}
            if not allowed or mode == "ignore":
                continue
            cand_raw = (
                (candidate.get("intent") or "").strip().lower()
                if key == "intent"
                else str(cand_vals.get(key) or "").strip().lower()
            )
            if not cand_raw:
                continue
            matched = cand_raw in allowed
            if mode == "dealbreaker" and not matched:
                return False, 0
            if mode == "prefer" and matched:
                bonus += 1
        return True, bonus

    def _collect_matches(
        candidate_docs: list[dict],
    ) -> list[tuple[bool, bool, int, float, float, MatchResult]]:
        collected: list[tuple[bool, bool, int, float, float, MatchResult]] = []
        for user in candidate_docs:
            if user_id in set(user.get("blocked_users") or []):
                continue
            eligible, pref_bonus = _dealbreaker_eval(user)
            if not eligible:
                continue
            other_uname = (user.get("username") or "").lower()
            other_hidden = {h.lower() for h in (user.get("hidden_usernames") or [])}
            if other_uname and other_uname in my_hidden:
                continue
            if my_username and my_username in other_hidden:
                continue
            age = user.get("age")
            if age is not None and (age < min_age or age > max_age):
                continue
            if interest_lower:
                user_interests = [i.lower() for i in user.get("interests", [])]
                if not any(interest_lower in i for i in user_interests):
                    continue
            if mood_lower:
                if mood_lower not in (user.get("mood_tag") or "").lower():
                    continue
            if intent_lower:
                if intent_lower not in (user.get("intent") or "").lower():
                    continue
            if city_lower:
                loc = f"{user.get('location_tag') or ''} {user.get('hometown') or ''}".lower()
                if city_lower not in loc:
                    continue

            uid = str(user["_id"])
            built = build_match_result(
                current_user,
                user,
                message_count=msg_counts.get(uid, 0),
            )
            if active_only and not built.is_online:
                continue
            if effective_max_dist is not None and built.distance_km is not None:
                if built.distance_km > effective_max_dist:
                    continue

            is_boosted = bool((user.get("boosted_until") or "") > now_iso)
            has_real_profile = bool(built.photos or built.username)
            dist_rank = -(built.distance_km or 9999.0) if nearby_only else 0.0
            collected.append(
                (is_boosted, has_real_profile, pref_bonus, dist_rank, built.compatibility_score, built)
            )
        return collected

    primary_excluded = (
        [ObjectId(user_id), *blocked_ids, *mutual_ids]
        if include_swiped
        else [ObjectId(user_id), *blocked_ids, *swiped_ids, *mutual_ids]
    )
    users = await db.users.find(_build_query(primary_excluded)).sort("_id", -1).limit(250).to_list(length=250)
    matches = _collect_matches(users)
    if not matches and not include_swiped and swiped_ids:
        # Fallback once small user pools are exhausted: revisit non-blocked, non-matched profiles.
        fallback_excluded = [ObjectId(user_id), *blocked_ids, *mutual_ids]
        fallback_users = await db.users.find(_build_query(fallback_excluded)).sort("_id", -1).limit(250).to_list(length=250)
        matches = _collect_matches(fallback_users)

    matches.sort(key=lambda item: (item[0], item[1], item[2], item[3], item[4]), reverse=True)
    return [item[5] for item in matches[:limit]]


@router.get("/mutual", response_model=list[MatchResult])
async def list_mutual_matches(user_id: str = Depends(get_current_user_id)):
    """Return mutual matches (sorted newest first)."""
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    if not current_user:
        raise HTTPException(status_code=404, detail="User not found")

    blocked_ids = set(current_user.get("blocked_users", []))
    match_docs = await db.matches.find({"users": user_id}).sort("_id", -1).to_list(length=100)

    other_ids: list[str] = []
    for doc in match_docs:
        pair = doc.get("users") or []
        other = next((u for u in pair if u != user_id), None)
        if other and other not in blocked_ids and other not in other_ids:
            other_ids.append(other)

    if not other_ids:
        return []

    oids = [ObjectId(oid) for oid in other_ids if ObjectId.is_valid(oid)]
    users = await db.users.find({"_id": {"$in": oids}}).to_list(length=len(oids))
    users_by_id = {str(u["_id"]): u for u in users}

    results: list[MatchResult] = []
    for oid in other_ids:
        u = users_by_id.get(oid)
        if not u:
            continue
        cnt = await db.messages.count_documents(
            {
                "$or": [
                    {"sender_id": user_id, "receiver_id": oid},
                    {"sender_id": oid, "receiver_id": user_id},
                ]
            }
        )
        results.append(build_match_result(current_user, u, message_count=cnt))
    return results


@router.delete("/{other_user_id}")
async def unmatch_user(
    other_user_id: str,
    user_id: str = Depends(get_current_user_id),
):
    db = get_db()
    pair = sorted([user_id, other_user_id])
    await db.matches.delete_many({"users": pair})
    await db.swipe_actions.delete_many(
        {"user_id": user_id, "target_user_id": other_user_id}
    )
    await db.date_plans.update_many(
        {"match_pair": pair, "status": {"$in": ["proposed", "accepted", "reschedule_proposed"]}},
        {"$set": {"status": "cancelled", "updated_at": now_utc().isoformat()}},
    )
    await db.messages.delete_many(
        {
            "$or": [
                {"sender_id": user_id, "receiver_id": other_user_id},
                {"sender_id": other_user_id, "receiver_id": user_id},
            ]
        }
    )
    return {"status": "unmatched"}


@router.get("/{match_user_id}", response_model=MatchResult)
async def match_detail(match_user_id: str, user_id: str = Depends(get_current_user_id)):
    if not ObjectId.is_valid(match_user_id):
        raise HTTPException(status_code=404, detail="User not found")
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    other_user = await db.users.find_one({"_id": ObjectId(match_user_id)})

    if not current_user or not other_user:
        raise HTTPException(status_code=404, detail="User not found")
    if match_user_id in set(current_user.get("blocked_users") or []) or user_id in set(
        other_user.get("blocked_users") or []
    ):
        raise HTTPException(status_code=404, detail="User not found")

    msg_count = await db.messages.count_documents(
        {
            "$or": [
                {"sender_id": user_id, "receiver_id": match_user_id},
                {"sender_id": match_user_id, "receiver_id": user_id},
            ]
        }
    )
    return build_match_result(current_user, other_user, message_count=msg_count)
