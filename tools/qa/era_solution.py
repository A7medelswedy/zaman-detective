"""QA helper: print each era's main-case solution path (npcs, objects, clues, lies, court). Usage: python tools/qa/era_solution.py"""
import json
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
ROOT = Path(__file__).resolve().parents[2]


def brief(v):
    """Drop long Arabic prose so only ids and conditions remain."""
    if isinstance(v, dict):
        return {k: brief(x) for k, x in v.items() if not k.endswith(("text", "_ar", "statement", "description", "say"))}
    if isinstance(v, list):
        return [brief(x) for x in v]
    return v[:40] if isinstance(v, str) else v


for era in ("prehistoric", "pharaonic", "fatimid"):
    d = json.loads((ROOT / "game" / "data" / "eras" / f"{era}.json").read_text(encoding="utf-8"))
    print("=====", era, list(d))
    d.update(d["case"])
    for key in ("culprit_id", "motive_id", "motive_options", "clues", "lies", "trial", "defense_trial"):
        if key in d:
            print(key, json.dumps(brief(d[key]), ensure_ascii=False)[:2200])
    for n in d["npcs"]:
        print("npc", json.dumps({k: brief(n[k]) for k in n if k in ("id", "lies", "facts", "knows", "gives", "location")}, ensure_ascii=False)[:600])
