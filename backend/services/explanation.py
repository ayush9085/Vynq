def generate_match_explanation(
    user_mbti: str,
    match_mbti: str,
    shared_interests: list[str],
    *,
    user_values: dict[str, str] | None = None,
    other_values: dict[str, str] | None = None,
    user_intent: str | None = None,
    other_intent: str | None = None,
) -> tuple[list[str], str]:
    reasons: list[str] = []
    uv = user_values or {}
    ov = other_values or {}

    if (user_intent or "").strip() and (other_intent or "").strip():
        if user_intent.strip().lower() == other_intent.strip().lower():
            reasons.append(f"You're both looking for {other_intent.strip().lower()}.")

    # Communication style
    if uv.get("comms_style") and ov.get("comms_style"):
        if uv["comms_style"] == ov["comms_style"]:
            reasons.append(f"You both prefer {ov['comms_style']} communication.")
        else:
            reasons.append(
                f"Your {uv['comms_style']} style may pair thoughtfully with their {ov['comms_style']} approach."
            )

    if uv.get("texting_freq") and ov.get("texting_freq") and uv["texting_freq"] == ov["texting_freq"]:
        label = {"light": "unhurried", "steady": "steady", "frequent": "frequent"}[ov["texting_freq"]]
        reasons.append(f"You seem to share a {label} texting rhythm.")

    # Social energy & planning
    if uv.get("social_energy") and ov.get("social_energy"):
        if uv["social_energy"] == ov["social_energy"]:
            energy_map = {
                "homebody": "quiet nights in",
                "balanced": "a mix of cozy nights and plans out",
                "social": "active social plans",
            }
            reasons.append(f"You both lean toward {energy_map.get(ov['social_energy'], 'similar social plans')}.")
        elif {uv["social_energy"], ov["social_energy"]} == {"homebody", "social"}:
            reasons.append("Your social pacing might balance each other well.")

    if uv.get("planning_style") and ov.get("planning_style"):
        if uv["planning_style"] == ov["planning_style"]:
            reasons.append(f"You both share a {ov['planning_style']} approach to plans.")
        elif uv["planning_style"] != ov["planning_style"]:
            reasons.append(
                f"Their {ov['planning_style']} side may balance your preference for {uv['planning_style']} plans."
            )

    # Lifestyle & family alignment
    if uv.get("family_plans") and ov.get("family_plans") and uv["family_plans"] == ov["family_plans"]:
        if ov["family_plans"] != "prefer_not_to_say":
            reasons.append("You seem aligned on future relationship and family outlook.")

    if uv.get("pets") and ov.get("pets") and uv["pets"] == ov["pets"] == "love_pets":
        reasons.append("You both share an affection for pets.")

    if shared_interests:
        if len(shared_interests) == 1:
            reasons.append(f"You share an interest in {shared_interests[0]}.")
        else:
            interest_text = ", ".join(shared_interests[:-1]) + f" and {shared_interests[-1]}"
            reasons.append(f"You share interests in {interest_text}.")

    # MBTI personality context
    if user_mbti[0] != match_mbti[0] and not (uv.get("social_energy") and ov.get("social_energy")):
        reasons.append("Your social energies may complement each other.")
    if user_mbti[1] == match_mbti[1]:
        reasons.append("You tend to process ideas in a similar way.")
    if user_mbti[2] != match_mbti[2]:
        reasons.append("Your analytical and emotional instincts may balance each other.")
    if user_mbti[3] == match_mbti[3] and not (uv.get("planning_style") and ov.get("planning_style")):
        reasons.append("Your everyday planning rhythms seem aligned.")

    if not reasons:
        reasons.append("Your profiles suggest room to discover natural chemistry together.")

    unique_reasons = list(dict.fromkeys(reasons))[:5]
    paragraph = " ".join(unique_reasons[:3])
    return unique_reasons, paragraph
