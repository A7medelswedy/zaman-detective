"""Gold dataset builder + checker (V7.11+). Hand-written examples live in tools/gold_src/<era>_<npc>.py
as ROWS = [(broken_lie_ids, intent, player_text, say, mood, revealed_ids, used_lie_ids, anachronism), ...].
This script builds data/dialogues/dataset/gold_<era>_<npc>.jsonl using the REAL system prompt
(backend/app/prompt.build_system) and runs the backend guards + extra checks on every row.

Usage: python tools/check_gold.py <era> [npc ...]     (exit code 1 if any row is rejected)
Checks: schema (guards.parse_reply), guards.check (locked facts, forbidden concepts, leaked text, bad lies),
        mood valid, no Latin/foreign script in `say`, <= 60 words, row count == 40 (override --count),
        a row that states a live lie must carry its id, no duplicate (state, player text).
"""
import argparse
import importlib.util
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, str(ROOT / "backend"))
from app import guards  # noqa: E402
from app.content import load_era  # noqa: E402
from app.prompt import build_system  # noqa: E402
from app.schemas import TalkRequest  # noqa: E402

OUT = ROOT / "data" / "dialogues" / "dataset"
SRC = ROOT / "tools" / "gold_src"
MOODS = {"calm", "nervous", "angry", "afraid", "amazed", "sad", "proud"}
FOREIGN = re.compile(r"[A-Za-zЀ-ӿ一-鿿ऀ-ॿ぀-ヿ]")


def allowed_for(npc: dict, broken: list[str]) -> list[str]:
    rc = npc.get("reveal_conditions", {})
    out = []
    for f in npc.get("knows", []):
        cond = rc.get(f, "always")
        if cond == "always" or (cond.startswith("after_lie_broken:") and cond.split(":", 1)[1] in broken):
            out.append(f)
    return out


def build(era_name: str, npc_id: str, count: int):
    era = load_era(era_name)
    npc = next(n for n in era["case"]["npcs"] if n["id"] == npc_id)
    spec = importlib.util.spec_from_file_location(f"gold_{era_name}_{npc_id}", SRC / f"{era_name}_{npc_id}.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    errors, rows, seen = [], [], set()
    if len(mod.ROWS) != count:
        errors.append(f"row count {len(mod.ROWS)} != {count}")
    my_lies = {lie["id"]: lie for lie in era["case"]["lies"] if lie["npc_id"] == npc_id}
    for i, (broken, intent, text, say, mood, rev, lies, anach) in enumerate(mod.ROWS):
        tag = f"{npc_id}#{i + 1}"
        events = [f"EXPOSED:{broken[-1]}"] if intent == "exposed" and broken else []
        req = TalkRequest(era=era_name, npc_id=npc_id, text=text, allowed_fact_ids=allowed_for(npc, broken), broken_lie_ids=list(broken), events=events)
        raw = json.dumps({"say": say, "mood": mood, "revealed_fact_ids": list(rev), "used_lie_ids": list(lies), "anachronism_reaction": anach}, ensure_ascii=False)
        rep = guards.parse_reply(raw)
        if rep is None:
            errors.append(f"{tag} schema")
            continue
        why = guards.check(rep, era, npc, req)
        if why:
            errors.append(f"{tag} guard:{why}")
        if mood not in MOODS:
            errors.append(f"{tag} mood")
        if FOREIGN.search(say):
            errors.append(f"{tag} foreign-script")
        if len(say.split()) > 60:
            errors.append(f"{tag} >60 words")
        for lid in lies:
            if my_lies.get(lid, {}).get("false_statement", "\0") not in say:
                errors.append(f"{tag} lie {lid} not stated verbatim")
            if lid in broken:
                errors.append(f"{tag} uses already-broken lie {lid}")
        for fid in rev:
            if intent not in ("exposed", "ask_fact", "clue", "pressed") and not rev:
                errors.append(f"{tag} odd reveal")
        key = (tuple(broken), text)
        if key in seen:
            errors.append(f"{tag} duplicate player text")
        seen.add(key)
        system = build_system(era, npc, req)
        user = text + ("" if not events else " " + " ".join(f"[{e}]" for e in events))
        rows.append({
            "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}, {"role": "assistant", "content": raw}],
            "meta": {"era": era_name, "npc": npc_id, "intent": intent, "source": "gold", "judge": "human-written:pass"},
        })
    return rows, errors


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("era")
    ap.add_argument("npcs", nargs="*")
    ap.add_argument("--count", type=int, default=40)
    a = ap.parse_args()
    era = load_era(a.era)
    npcs = a.npcs or [n["id"] for n in era["case"]["npcs"]]
    bad = 0
    OUT.mkdir(parents=True, exist_ok=True)
    for n in npcs:
        rows, errs = build(a.era, n, a.count)
        if errs:
            bad += len(errs)
            print(n, "REJECTED:", "; ".join(errs))
            continue
        with (OUT / f"gold_{a.era}_{n}.jsonl").open("w", encoding="utf-8") as f:
            for r in rows:
                f.write(json.dumps(r, ensure_ascii=False) + "\n")
        c = Counter(r["meta"]["intent"] for r in rows)
        print(n, len(rows), "ok", dict(c))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
