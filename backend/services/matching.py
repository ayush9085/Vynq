import re

from .explanation import generate_match_explanation


_ANTHEM_STOP_WORDS = {
    "the", "and", "feat", "featuring", "with", "remix", "version", "live", "song",
}


def _anthem_tokens(raw: str | None) -> set[str]:
    if not raw:
        return set()
    tokens = re.findall(r"[a-z0-9]{3,}", raw.lower())
    return {t for t in tokens if t not in _ANTHEM_STOP_WORDS}


def _axis_score(user_mbti: str, other_mbti: str) -> int:
    score = 0

    # E/I opposite = +25
    if user_mbti[0] != other_mbti[0]:
        score += 25

    # N/S same = +25
    if user_mbti[1] == other_mbti[1]:
        score += 25

    # T/F opposite = +25
    if user_mbti[2] != other_mbti[2]:
        score += 25

    # J/P same = +25
    if user_mbti[3] == other_mbti[3]:
        score += 25

    return score


def compute_match(user: dict, other: dict) -> dict:
    user_mbti = user.get("mbti") or "ENFP"
    other_mbti = other.get("mbti") or "ENFP"

    user_interests = {i.lower() for i in user.get("interests", [])}
    other_interests = {i.lower() for i in other.get("interests", [])}

    shared = sorted(user_interests.intersection(other_interests))

    base = _axis_score(user_mbti, other_mbti)
    interest_score = min(20, len(shared) * 5)

    my_vals = dict(user.get("values_lifestyle") or {})
    other_vals = dict(other.get("values_lifestyle") or {})
    values_adjustment = 0.0
    comparable_keys = (
        "comms_style",
        "texting_freq",
        "comms_channel",
        "conflict_style",
        "social_energy",
        "planning_style",
        "affection_style",
        "smoking",
        "drinking",
        "fitness",
        "sleep_schedule",
        "pets",
        "family_plans",
        "relationship_pace",
    )
    for k in comparable_keys:
        if my_vals.get(k) and other_vals.get(k):
            if my_vals[k] == other_vals[k]:
                values_adjustment += 3.5
            elif k in {"planning_style", "social_energy"}:
                values_adjustment += 1.5

    my_intent = (user.get("intent") or "").strip().lower()
    other_intent = (other.get("intent") or "").strip().lower()
    if my_intent and other_intent and my_intent == other_intent:
        values_adjustment += 6.0

    my_anthem_tokens = _anthem_tokens(user.get("anthem"))
    their_anthem_tokens = _anthem_tokens(other.get("anthem"))
    shared_music = sorted(my_anthem_tokens.intersection(their_anthem_tokens))
    music_bonus = 3 if shared_music else 0

    mbti_base = float(base + interest_score + music_bonus)
    total = min(99.0, max(25.0, round(mbti_base + min(20.0, values_adjustment), 1)))

    reasons, explanation = generate_match_explanation(
        user_mbti,
        other_mbti,
        shared,
        user_values=my_vals,
        other_values=other_vals,
        user_intent=user.get("intent"),
        other_intent=other.get("intent"),
    )

    return {
        "compatibility_score": total,
        "shared_interests": shared,
        "reasons": reasons,
        "connection_insights": reasons,
        "explanation": explanation,
    }
