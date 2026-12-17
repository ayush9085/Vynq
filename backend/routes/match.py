from bson import ObjectId
from fastapi import APIRouter, Depends, HTTPException, Query

if __package__ and __package__.startswith("backend"):
    from ..database.connection import get_db
    from ..database.models import MatchResult
    from .user import get_current_user_id
    from ..services.matching import compute_match
else:
    from database.connection import get_db
    from database.models import MatchResult
    from routes.user import get_current_user_id
    from services.matching import compute_match

router = APIRouter(prefix="/api/matches", tags=["matches"])


@router.get("/find", response_model=list[MatchResult])
async def find_matches(
    limit: int = Query(default=20, ge=1, le=50),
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
    excluded_ids = [ObjectId(user_id), *blocked_ids]

    # Fetch recent & existing profiles (most recent first) before sorting by compatibility
    # so newly signed-up real accounts are never hidden behind older seeded users.
    cursor = (
        db.users.find({"_id": {"$nin": excluded_ids}, "mbti": {"$ne": None}})
        .sort("_id", -1)
        .limit(200)
    )
    users = await cursor.to_list(length=200)

    matches: list[MatchResult] = []
    for user in users:
        result = compute_match(current_user, user)
        matches.append(
            MatchResult(
                match_user_id=str(user["_id"]),
                name=f"{user.get('first_name', '')} {user.get('last_name', '')}".strip(),
                username=user.get("username"),
                mbti=user.get("mbti", "----"),
                compatibility_score=result["compatibility_score"],
                shared_interests=result["shared_interests"],
                explanation=result["explanation"],
                reasons=result["reasons"],
                bio=user.get("bio"),
                photo_version=user.get("photo_version"),
            )
        )

    matches.sort(key=lambda m: m.compatibility_score, reverse=True)
    return matches[:limit]


@router.get("/{match_user_id}", response_model=MatchResult)
async def match_detail(match_user_id: str, user_id: str = Depends(get_current_user_id)):
    if not ObjectId.is_valid(match_user_id):
        raise HTTPException(status_code=404, detail="User not found")
    db = get_db()
    current_user = await db.users.find_one({"_id": ObjectId(user_id)})
    other_user = await db.users.find_one({"_id": ObjectId(match_user_id)})

    if not current_user or not other_user:
        raise HTTPException(status_code=404, detail="User not found")

    me_for_match = dict(current_user)
    if not me_for_match.get("mbti"):
        me_for_match["mbti"] = "ENFP"
    other_for_match = dict(other_user)
    if not other_for_match.get("mbti"):
        other_for_match["mbti"] = "ENFP"

    result = compute_match(me_for_match, other_for_match)
    return MatchResult(
        match_user_id=str(other_user["_id"]),
        name=f"{other_user.get('first_name', '')} {other_user.get('last_name', '')}".strip(),
        username=other_user.get("username"),
        mbti=other_user.get("mbti") or "----",
        compatibility_score=result["compatibility_score"],
        shared_interests=result["shared_interests"],
        explanation=result["explanation"],
        reasons=result["reasons"],
        bio=other_user.get("bio"),
        photo_version=other_user.get("photo_version"),
    )
