"""V20: build the v3 training set = the v2 set re-rendered with the V20 system prompt + the new life/follow-up data.

Why re-render: since V20 the game sends every character's voice sheet and the "talk freely about your life" rule in
the system prompt (backend/app/prompt.py). A model trained on the old prompt would see a prompt at play time that it
never saw in training, so every old row gets the same two additions the live prompt has. Nothing else changes.

Inputs : data/dialogues/dataset_v2/{train,val,test}.jsonl, data/dialogues/dataset_v3/life.jsonl
Outputs: data/dialogues/dataset_v3/{train,val,test}.jsonl + stats.json
test   = the v2 test set (held-out NPCs), re-rendered, so v2 vs v3 compare on the same unseen characters.

  python tools/merge_v3.py [--life-weight 1]
"""
import argparse
import hashlib
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
sys.path.insert(0, str(ROOT / "tools"))

from app import guards  # noqa: E402
from app.content import load_era  # noqa: E402
from app.local_prompt import voice_lines  # noqa: E402
from app.prompt import _RULES  # noqa: E402
from validator import check_arabic_text  # noqa: E402

V2 = ROOT / "data" / "dialogues" / "dataset_v2"
V3 = ROOT / "data" / "dialogues" / "dataset_v3"
FREE_LINE = next(line for line in _RULES.splitlines() if line.startswith("- اتكلم بحرية"))
OLD_RULES = "\n".join(line for line in _RULES.splitlines() if line != FREE_LINE)


def read(p: Path) -> list[dict]:
    return [json.loads(x) for x in p.read_text(encoding="utf-8").splitlines() if x.strip()] if p.is_file() else []


_eras: dict = {}


def rerender(system: str, era_id: str, npc_id: str) -> str:
    """Old prompt -> V20 prompt: the free-talk rule and the voice sheet lines, exactly where build_system puts them."""
    # life rows generated before the taboo-word line was dropped from the voice card (it primed those words)
    system = "\n".join(x for x in system.split("\n") if not x.startswith("كلمات مش من زمنك"))
    if system.startswith(OLD_RULES) and FREE_LINE not in system:
        system = _RULES + system[len(OLD_RULES):]
    if "عاداتك:" in system or "صوتك:" in system:
        return system
    if era_id not in _eras:
        try:
            _eras[era_id] = load_era(era_id)
        except Exception:  # hub / unknown: no era card
            _eras[era_id] = None
    era = _eras[era_id]
    npc = next((n for n in era["case"]["npcs"] if n["id"] == npc_id), None) if era else None
    if npc is None:  # hub speakers (archivist, forger, inner voice) have no case card
        return system
    extra = voice_lines(era, npc)
    lines = system.split("\n")
    for i, line in enumerate(lines):
        if line.startswith("أسلوب الكلام:"):
            return "\n".join(lines[: i + 1] + extra + lines[i + 1:])
    return system


def ok(r: dict) -> str | None:
    m = r.get("messages") or []
    roles = [x.get("role") for x in m]
    if len(m) < 3 or roles[0] != "system" or roles[-1] != "assistant" or roles[1::2] != ["user"] * len(roles[1::2]):
        return "roles"
    rep = guards.parse_reply(m[-1]["content"])
    if rep is None:
        return "schema"
    if len(rep.say.split()) > guards.MAX_WORDS:
        return "too long"
    if check_arabic_text(rep.say):
        return "foreign script"
    return None


def fix(r: dict) -> dict:
    meta = r.get("meta", {})
    m = [dict(x) for x in r["messages"]]
    m[0]["content"] = rerender(m[0]["content"], meta.get("era", ""), meta.get("npc", ""))
    return {"messages": m, "meta": meta}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--life-weight", type=int, default=1)
    a = ap.parse_args()
    stats: dict = {"rejected": Counter()}
    out = {}
    for split in ("train", "val", "test"):
        rows = []
        for r in read(V2 / f"{split}.jsonl"):
            why = ok(r)
            if why:
                stats["rejected"][why] += 1
                continue
            rows.append(fix(r))
        out[split] = rows
    life = read(V3 / "life.jsonl")
    held = {"fatimid/umm_hamdan", "pharaonic/bata", "prehistoric/oba"}
    added = Counter()
    for r in life:
        if f"{r['meta']['era']}/{r['meta']['npc']}" in held or ok(r):
            stats["rejected"]["life"] += 1
            continue
        h = int(hashlib.md5(json.dumps(r["messages"], ensure_ascii=False).encode()).hexdigest(), 16)
        if h % 20 == 0:
            out["val"].append(fix(r))
            added["val"] += 1
        else:
            out["train"] += [fix(r)] * a.life_weight
            added["train"] += a.life_weight
    V3.mkdir(parents=True, exist_ok=True)
    for split, rows in out.items():
        with (V3 / f"{split}.jsonl").open("w", encoding="utf-8") as f:
            for r in rows:
                f.write(json.dumps(r, ensure_ascii=False) + "\n")
    stats.update({k: len(v) for k, v in out.items()})
    stats["life_rows"] = len(life)
    stats["life_added"] = dict(added)
    stats["intents_train"] = Counter(r["meta"].get("intent", "?") for r in out["train"])
    stats["rerendered_with_voice"] = sum("عاداتك:" in r["messages"][0]["content"] for r in out["train"])
    (V3 / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1, default=dict), encoding="utf-8")
    print(json.dumps({k: v for k, v in stats.items() if k != "intents_train"}, ensure_ascii=False, default=dict))


if __name__ == "__main__":
    main()
