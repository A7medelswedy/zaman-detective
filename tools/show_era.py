"""Print a compact view of one compiled era (helper for writing gold data). Usage: show_era.py <era>"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
from app.content import fact_text, load_era  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")
e = load_era(sys.argv[1])
c = e["case"]
print(e["meta"]["name_ar"], e["meta"]["year_label"])
print(c["premise"])
print(e["belief_frame"])
print(e["register"])
print("FORBIDDEN", e["forbidden_concepts"])
for n in c["npcs"]:
    print("\n##", n["id"], n["name"], n["persona"])
    print(n.get("knows"), n.get("reveal_conditions"), n.get("lies"))
    for f in n.get("knows", []):
        print(" F", f, fact_text(e, f))
for lie in c["lies"]:
    print("L", json.dumps(lie, ensure_ascii=False))
print(list(c.keys()))
for k in ("clues", "solution"):
    print(k, json.dumps(c.get(k), ensure_ascii=False)[:1800])
