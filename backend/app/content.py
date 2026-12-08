"""Loads compiled era JSON (game/data/eras/*.json). The backend never edits it."""
import json
import os
from functools import lru_cache
from pathlib import Path

DEFAULT_DIR = Path(__file__).resolve().parents[2] / "game" / "data" / "eras"


def content_dir() -> Path:
    return Path(os.environ.get("CONTENT_DIR", str(DEFAULT_DIR)))


@lru_cache(maxsize=8)
def load_era(era: str) -> dict | None:
    p = content_dir() / f"{era}.json"
    if not p.is_file():
        return None
    return json.loads(p.read_text(encoding="utf-8"))


def for_case(era_data: dict, case_id: str | None) -> dict | None:
    """The era as seen from one case: "case" is replaced by the requested one (default: the main case).
    Prompt and guards only read era["case"], so they follow automatically. Unknown id -> None."""
    if not case_id or case_id == era_data["case"].get("id"):
        return era_data
    case = next((c for c in era_data.get("cases", []) if c.get("id") == case_id), None)
    return {**era_data, "case": case} if case else None


def find_npc(era_data: dict, npc_id: str) -> dict | None:
    return next((n for n in era_data["case"]["npcs"] if n["id"] == npc_id), None)


def fact_text(era_data: dict, fact_id: str) -> str | None:
    return next((f["text"] for f in era_data["case"]["facts"] if f["id"] == fact_id), None)
