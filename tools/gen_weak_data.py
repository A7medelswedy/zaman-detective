"""V15.1: more training data for the intents the local model is worst at (Gemini writes, Gemini judges, keep >= 4).

Usage: python tools/gen_weak_data.py [--n 300]      (key from backend/.env; resumes and appends)
V16.3: --voices adds the NPC voice sheet (content/voices.yaml) to the TEACHER prompt only; --npcs a,b limits
generation to the NPCs the persona eval found weakest (backend/eval/persona_*.jsonl).
Writes data/dialogues/dataset_v2/{train,val,test}.jsonl + extra_weak.jsonl + stats.json. val and test are copied
unchanged; the held-out NPCs of the old split are never generated for, so the test set stays unseen.
"""
import argparse
import asyncio
import json
import random
import shutil
from collections import Counter

import gen_dataset as gd

WEAK = ("injection", "anachronism", "alibi", "ask_fact", "locked")
OUT = gd.OUT.parent / "dataset_v2"


def read(path):
    return [json.loads(x) for x in path.read_text(encoding="utf-8").splitlines() if x.strip()] if path.is_file() else []


def pick_items(n: int, held: set[str], seen: set, rng: random.Random, only: set[str] | None = None):
    """Balanced over the weak intents, skipping held-out NPCs and prompts already generated."""
    by_kind = {k: [] for k in WEAK}
    for en in gd.ERAS:
        era = gd.load_era(en)
        for npc, req, kind, want in gd.scenarios(en, era, rng):
            if only and npc["id"] not in only:
                continue
            if kind in by_kind and f"{en}/{npc['id']}" not in held and (npc["id"], req.text) not in seen:
                by_kind[kind].append((en, era, npc, req, kind, want))
    for items in by_kind.values():
        rng.shuffle(items)
    mixed = [item for group in zip(*(v[: n // len(WEAK) + 1] for v in by_kind.values())) for item in group]
    return mixed[:n]


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=300, help="scenarios to try; about half survive guards and judge")
    ap.add_argument("--seed", type=int, default=151)
    ap.add_argument("--voices", action="store_true", help="V16.3: teacher prompt includes the voice sheet")
    ap.add_argument("--npcs", default="", help="V16.3: comma list of NPC ids (weakest by persona eval)")
    a = ap.parse_args()
    held = set(json.loads((gd.OUT / "stats.json").read_text(encoding="utf-8"))["held_out_npcs"])
    OUT.mkdir(parents=True, exist_ok=True)
    extra = read(OUT / "extra_weak.jsonl")
    seen = {(r["meta"]["npc"], r["messages"][1]["content"]) for r in extra}
    only = set(filter(None, a.npcs.split(","))) or None
    items = pick_items(a.n, held, seen, random.Random(a.seed), only)
    run_args = argparse.Namespace(concurrency=2, min_judge=4, voices=a.voices)
    for i in range(0, len(items), 20):  # save per batch: a quota stop keeps what was made
        batch = await gd.run_gemini(items[i : i + 20], run_args, random.Random(a.seed))
        extra += batch
        (OUT / "extra_weak.jsonl").write_text(
            "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in extra), encoding="utf-8")
        print(f"batch {i // 20 + 1}: kept {len(batch)} (total {len(extra)})", flush=True)
        if not batch:
            break  # most likely the quota is spent
        await asyncio.sleep(20)
    train = read(gd.OUT / "train.jsonl") + extra * 2  # judged lines weigh more than template lines
    random.Random(a.seed).shuffle(train)
    (OUT / "train.jsonl").write_text("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in train), encoding="utf-8")
    for name in ("val", "test"):
        shutil.copy(gd.OUT / f"{name}.jsonl", OUT / f"{name}.jsonl")
    stats = {"train": len(train), "extra_unique": len(extra), "held_out_npcs": sorted(held),
             "extra_by_intent": Counter(r["meta"]["intent"] for r in extra)}
    (OUT / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    asyncio.run(main())
