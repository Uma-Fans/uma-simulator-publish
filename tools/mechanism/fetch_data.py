"""Fetch GameTora structured data into design/mechanism/."""

from __future__ import annotations

import hashlib
import json
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

GAMETORA_MANIFEST_URL = "https://gametora.com/data/manifests/umamusume.json"
GAMETORA_DATA_BASE = "https://gametora.com/data/umamusume"
USER_AGENT = "Mozilla/5.0"
REQUEST_TIMEOUT_SECONDS = 30
MAX_ATTEMPTS = 3

GAMETORA_DATASETS: list[tuple[str, str]] = [
    ("characters", "characters.json"),
    ("character-cards", "character_cards.json"),
    ("skills", "skills.json"),
    ("evolutions", "evolutions.json"),
    ("racetracks", "racetracks.json"),
    ("racetracks_extended", "racetracks_extended.json"),
    ("static/skill_conditions", "skill_conditions.json"),
    ("static/skill_condition_values", "skill_condition_values.json"),
    ("static/skill_effect_values", "skill_effect_values.json"),
]

# Tuple format: (slug, char_id, preferred_card_id or None for non-playable NPCs)
ROSTER_MAPPING: list[tuple[str, int, int | None]] = [
    ("admire-vega", 1033, 103301),
    ("agnes-digital", 1019, 101901),
    ("air-groove", 1018, 101801),
    ("calstone-light-o", 1120, 112001),
    ("daiwa-scarlet", 1009, 100901),
    ("darley-arabian", 9040, None),
    ("el-condor-pasa", 1014, 101401),
    ("fenomeno", 1127, 112701),
    ("fuji-kiseki", 1005, 100501),
    ("gold-ship", 1007, 100701),
    ("grass-wonder", 1011, 101101),
    ("happy-meek", 2001, None),
    ("hishi-akebono", 1028, 102801),
    ("hishi-amazon", 1012, 101201),
    ("maruzensky", 1004, 100401),
    ("matikane-tanhauser", 1062, 106201),
    ("mayano-top-gun-halloween", 1024, 102403),
    ("meisho-doto", 1058, 105801),
    ("meisho-doto-halloween", 1058, 105802),
    ("mejiro-mcqueen", 1013, 101301),
    ("narita-brian", 1016, 101601),
    ("narita-top-road", 1077, 107701),
    ("oguri-cap", 1006, 100601),
    ("rigantona", 2006, None),
    ("satono-diamond", 1067, 106701),
    ("seiun-sky", 1020, 102001),
    ("silence-suzuka", 1002, 100201),
    ("special-week", 1001, 100101),
    ("speed-symboli", 9047, None),
    ("still-in-love", 1097, 109701),
    ("super-creek", 1045, 104501),
    ("super-creek-mummy", 1045, 104502),
    ("symboli-rudolf", 1017, 101701),
    ("taiki-shuttle", 1010, 101001),
    ("tamamo-cross", 1021, 102101),
    ("tm-opera-o", 1015, 101501),
    ("tokai-teio", 1003, 100301),
    ("twin-turbo", 1066, 106601),
    ("vodka", 1008, 100801),
]


def fetch_bytes(url: str) -> bytes:
    """Download URL bytes using Mozilla/5.0 User-Agent with retries."""
    last_err: Exception | None = None
    for attempt in range(1, MAX_ATTEMPTS + 1):
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT_SECONDS) as resp:
                return resp.read()
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            last_err = exc
            if attempt < MAX_ATTEMPTS:
                time.sleep(attempt)
    raise RuntimeError(f"Failed to fetch {url} after {MAX_ATTEMPTS} attempts: {last_err}")


def fetch_json(url: str) -> Any:
    """Download and parse JSON from URL."""
    raw = fetch_bytes(url)
    return json.loads(raw.decode("utf-8"))


def write_json_file(path: Path, payload: Any) -> dict[str, Any]:
    """Serialize JSON with consistent formatting and return file metadata."""
    rendered = json.dumps(payload, indent=2, ensure_ascii=False) + "\n"
    path.parent.mkdir(parents=True, exist_ok=True)
    data = rendered.encode("utf-8")
    path.write_bytes(data)
    meta: dict[str, Any] = {
        "bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
    }
    if isinstance(payload, (list, dict)):
        meta["records"] = len(payload)
    return meta


def build_roster_dataset(
    characters_data: list[dict[str, Any]],
    cards_data: list[dict[str, Any]],
    skills_data: list[dict[str, Any]],
    evolutions_data: list[dict[str, Any]],
) -> list[dict[str, Any]]:
    """Join GameTora datasets for the pinned roster."""
    char_by_id = {c["char_id"]: c for c in characters_data}
    card_by_id = {c["card_id"]: c for c in cards_data}
    cards_by_char: dict[int, list[dict[str, Any]]] = {}
    for card in cards_data:
        cards_by_char.setdefault(card["char_id"], []).append(card)
    skill_by_id = {s["id"]: s for s in skills_data}
    evolutions_by_card: dict[int, list[dict[str, Any]]] = {
        entry["card_id"]: entry.get("evolutions", [])
        for entry in evolutions_data
        if isinstance(entry, dict) and "card_id" in entry
    }

    roster_entries: list[dict[str, Any]] = []
    for slug, char_id, preferred_card_id in ROSTER_MAPPING:
        char_obj = char_by_id.get(char_id)
        if char_obj is None:
            raise RuntimeError(f"Character {char_id} ({slug}) not found in GameTora characters.json")

        all_cards = sorted(cards_by_char.get(char_id, []), key=lambda c: c["card_id"])
        all_card_ids = [c["card_id"] for c in all_cards]

        matched_card: dict[str, Any] | None = None
        if preferred_card_id is not None:
            matched_card = card_by_id.get(preferred_card_id)
            if matched_card is None:
                raise RuntimeError(
                    f"Preferred card_id {preferred_card_id} for {slug} not found in character_cards.json"
                )

        card_evolutions = (
            evolutions_by_card.get(preferred_card_id, []) if preferred_card_id is not None else []
        )

        missing_skill_ids: list[int] = []
        resolved_skills: dict[str, list[dict[str, Any]]] = {
            "unique": [],
            "innate": [],
            "awakening": [],
            "event": [],
            "evolved": [],
        }

        if matched_card is not None:
            category_ids: dict[str, list[int]] = {
                "unique": list(matched_card.get("skills_unique", []) or []),
                "innate": list(matched_card.get("skills_innate", []) or []),
                "awakening": list(matched_card.get("skills_awakening", []) or []),
                "event": list(matched_card.get("skills_event", []) or []),
                "evolved": [
                    ev["new"] for ev in card_evolutions if isinstance(ev, dict) and "new" in ev
                ],
            }
            for cat, id_list in category_ids.items():
                for sid in id_list:
                    skill_obj = skill_by_id.get(sid)
                    if skill_obj is None:
                        if sid not in missing_skill_ids:
                            missing_skill_ids.append(sid)
                    else:
                        resolved_skills[cat].append(skill_obj)

        roster_entries.append(
            {
                "slug": slug,
                "char_id": char_id,
                "playable": preferred_card_id is not None,
                "character": char_obj,
                "matched_card_id": preferred_card_id,
                "matched_card": matched_card,
                "all_card_ids": all_card_ids,
                "evolutions": card_evolutions,
                "skills": resolved_skills,
                "missing_skill_ids": missing_skill_ids,
            }
        )

    return roster_entries


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    mech_dir = repo_root / "design" / "mechanism"
    gametora_dir = mech_dir / "gametora"
    roster_dir = mech_dir / "roster"

    files_meta: dict[str, dict[str, Any]] = {}
    sources_meta: dict[str, Any] = {
        "gametora_manifest": {"url": GAMETORA_MANIFEST_URL},
        "gametora_datasets": {},
    }

    print(f"Fetching GameTora manifest from {GAMETORA_MANIFEST_URL} ...")
    manifest = fetch_json(GAMETORA_MANIFEST_URL)

    loaded_datasets: dict[str, Any] = {}
    for manifest_key, out_filename in GAMETORA_DATASETS:
        if manifest_key not in manifest:
            raise RuntimeError(f"Missing expected key '{manifest_key}' in GameTora manifest")
        dataset_hash = manifest[manifest_key]
        url = f"{GAMETORA_DATA_BASE}/{manifest_key}.{dataset_hash}.json"
        print(f"Fetching {manifest_key} ({dataset_hash}) ...")
        payload = fetch_json(url)
        loaded_datasets[manifest_key] = payload
        out_path = gametora_dir / out_filename
        rel_path = f"gametora/{out_filename}"
        files_meta[rel_path] = write_json_file(out_path, payload)
        sources_meta["gametora_datasets"][manifest_key] = {
            "manifest_key": manifest_key,
            "hash": dataset_hash,
            "url": url,
            "output_file": rel_path,
        }

    print("Building roster/roster_characters.json for the pinned roster ...")
    roster_entries = build_roster_dataset(
        characters_data=loaded_datasets["characters"],
        cards_data=loaded_datasets["character-cards"],
        skills_data=loaded_datasets["skills"],
        evolutions_data=loaded_datasets["evolutions"],
    )
    roster_path = roster_dir / "roster_characters.json"
    files_meta["roster/roster_characters.json"] = write_json_file(roster_path, roster_entries)

    manifest_out = {
        "fetched_at_utc": datetime.now(timezone.utc).isoformat(),
        "sources": sources_meta,
        "files": files_meta,
    }
    write_json_file(mech_dir / "source_manifest.json", manifest_out)
    print("Done. Wrote datasets to design/mechanism/.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
