"""Build the small v1 gameplay catalog offline from the pinned source snapshot."""

import csv
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "design/mechanism"
RESOURCES = ROOT / "backend/src/main/resources"
STATS = ("speed", "stamina", "power", "guts", "wit")
GRADES = ("turf", "dirt", "sprint", "mile", "medium", "long", "frontRunner",
          "paceChaser", "lateSurger", "endCloser")
SURFACES = {1: "Turf", 2: "Dirt"}
STAGES = [("qualifier", 6, 5), ("cup", 13, 4), ("classic", 20, 3),
          ("semifinal", 26, 3), ("final", 30, 1)]


def read(path):
    return json.loads(path.read_bytes())


def checked_sources():
    for name, meta in read(SOURCE / "source_manifest.json")["files"].items():
        data = (SOURCE / name).read_bytes()
        if len(data) != meta["bytes"] or hashlib.sha256(data).hexdigest() != meta["sha256"]:
            raise ValueError(f"Source changed: {name}")


def profile(row, custom):
    card = row["matched_card"] or custom[str(row["char_id"])]
    offers = list(card["skills_innate"])
    if card["card_id"] == 112001:
        offers.append(203071)
    return {
        "characterId": row["char_id"], "profileId": card["card_id"],
        "slug": row["slug"], "name": row["character"]["name_en"],
        "stats": dict(zip(STATS, card["base_stats"], strict=True)),
        "growth": dict(zip(STATS, card["stat_bonus"], strict=True)),
        "aptitudes": dict(zip(GRADES, card["aptitude"], strict=True)),
        "offers": offers, "uniqueVersions": card.get("skills_unique", []),
        "authored": not row["matched_card"],
    }


def schedule(row):
    return {
        "characterId": int(row["character"]),
        "preferences": {"focus": row["focus"], "recovery": int(row["recovery"]),
                        "social": int(row["social"])},
        "goals": [{"turn": turn, "courseId": int(row[name]), "top": top,
                   "stage": name.capitalize()} for name, turn, top in STAGES],
    }


def course(raw, venue):
    return {
        "courseId": raw["id"], "venueId": venue["id"], "venue": venue["name_en"],
        "length": raw["length"], "distance": ["Sprint", "Mile", "Medium", "Long"][raw["distance"]-1],
        "surface": SURFACES[raw["terrain"]],
        "direction": {1: "Right", 2: "Left", 4: "Straight"}[raw["turn"]],
        "corners": raw["corners"], "slopes": raw["slopes"],
        "straights": raw["straights"], "laps": raw["laps"], "thresholds": raw["statThresholds"],
        "changes": [{"start": t["start"], "surface": SURFACES[t["terrain"]]}
                    for t in raw["terrainChanges"]],
    }


def skill(raw):
    return {
        "id": raw["id"], "name": raw.get("name_en") or raw["enname"],
        "description": raw.get("endesc") or raw.get("desc_en") or raw["jpdesc"],
        "cost": raw.get("cost"), "activation": raw["activation"],
        "groups": [{
            "condition": group["condition"], "precondition": group.get("precondition"),
            "baseTime": group["base_time"], "cooldown": group.get("cd", 0),
            "effects": [{"kind": e["type"], "amount": e["value"], "target": e.get("target", 0),
                         "detail": e.get("target_details", 0),
                         "additional": e.get("additional_activation", 0)} for e in group["effects"]],
        } for group in raw["condition_groups"]],
    }


def build():
    checked_sources()
    custom = read(RESOURCES / "custom-profiles.json")
    profiles = [profile(row, custom) for row in read(SOURCE / "roster/roster_characters.json")]
    ids = {i for p in profiles if not p["authored"] for i in p["offers"] + p["uniqueVersions"]}
    skills = [skill(r) for r in read(SOURCE / "gametora/skills.json") if r["id"] in ids]
    deps = {int(i) for i in re.findall(r"is_used_skill_id==([0-9]+)", str(skills))}
    if deps - ids or len(skills) != 120 or {s["id"] for s in skills} != ids:
        raise ValueError(f"Unexpected v1 skill selection or missing references: {deps - ids}")
    venues = {str(v["id"]): v for v in read(SOURCE / "gametora/racetracks_extended.json")}
    courses = [course(c, venues[str(v["id"])]) for v in read(SOURCE / "gametora/racetracks.json")
               for c in v["courses"]]
    with (RESOURCES / "schedules.csv").open(encoding="utf8") as source:
        schedules = [schedule(row) for row in csv.DictReader(source)]
    # Spread each stage over three race days. Keep entrants for one event together.
    # Every field can then recruit idle rivals without scheduling a runner twice.
    for i, (_, turn, _) in enumerate(STAGES):
        fields = {}
        for row in schedules:
            goal = row["goals"][i]
            fields.setdefault(goal["courseId"], []).append(goal)
        counts = [0, 0, 0]
        for _, group in sorted(fields.items(), key=lambda item: (-len(item[1]), item[0])):
            day = min(range(3), key=lambda j: counts[j])
            counts[day] += len(group)
            for goal in group:
                goal["turn"] = turn - (2 if i == 4 else 1) + day
    return {"profiles": profiles, "skills": skills, "courses": courses, "schedules": schedules,
            "activities": read(RESOURCES / "activities.json")}


if __name__ == "__main__":
    dest = Path(sys.argv[1])
    result = json.dumps(build(), separators=(",", ":"), sort_keys=True).encode("ascii")
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not dest.exists() or dest.read_bytes() != result:
        dest.write_bytes(result)
