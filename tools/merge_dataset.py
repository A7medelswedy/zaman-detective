"""V7.15: merge template + gold data into train/val/test (held-out NPCs), guard the whole set.

Usage: python tools/merge_dataset.py [--gold-weight 3]
Inputs : template data regenerated deterministically (tools/gen_dataset.py logic) +
         data/dialogues/dataset/gold_*.jsonl (authored by Claude under the human's direction)
Outputs: data/dialogues/dataset/{train,val,test}.jsonl + stats.json
Split  : whole NPCs are held out for test (~1 in 5 per era, chosen by md5); hub NPCs
         (archivist, forger, inner_voice) stay in train. Gold is repeated N times in TRAIN only.
"""
import argparse
import hashlib
import json
import random
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
sys.path.insert(0, str(ROOT / "tools"))
from app import guards  # noqa: E402
from validator import check_arabic_text  # noqa: E402

DS = ROOT / "data" / "dialogues" / "dataset"
ERAS = ("prehistoric", "pharaonic", "fatimid")


def read(p: Path) -> list[dict]:
    return [json.loads(x) for x in p.read_text(encoding="utf-8").splitlines() if x.strip()]


def template_rows() -> list[dict]:
    tmp = Path(tempfile.mkdtemp(prefix="zaman_tpl_"))
    subprocess.run([sys.executable, str(ROOT / "tools" / "gen_dataset.py"), "--mode", "template",
                    "--out", str(tmp)], check=True, stdout=subprocess.DEVNULL)
    rows = []
    for n in ("train", "val", "test"):
        rows += read(tmp / f"{n}.jsonl")
    return rows


def guard_row(r: dict) -> str | None:
    m = r.get("messages")
    if not isinstance(m, list) or [x.get("role") for x in m] != ["system", "user", "assistant"]:
        return "roles"
    rep = guards.parse_reply(m[2]["content"])
    if rep is None:
        return "schema"
    if len(rep.say.split()) > guards.MAX_WORDS:
        return "too long"
    low = rep.say.lower()
    if any(k in low for k in guards._LEAK_MARKERS):
        return "leak marker"
    if check_arabic_text(rep.say):
        return "foreign script"
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--gold-weight", type=int, default=3)
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()
    rng = random.Random(args.seed)

    tpl = template_rows()
    gold = []
    for f in sorted(DS.glob("gold_*.jsonl")):
        gold += read(f)

    rejected = Counter()
    seen, rows = set(), []
    dup = 0
    for r in gold + tpl:  # gold first so it wins duplicates
        err = guard_row(r)
        if err:
            rejected[err] += 1
            continue
        k = tuple(m["content"] for m in r["messages"])
        if k in seen:
            dup += 1
            continue
        seen.add(k)
        rows.append(r)

    key = lambda r: (r["meta"]["era"], r["meta"]["npc"])  # noqa: E731
    held = set()
    for en in ERAS:
        names = sorted({n for e, n in map(key, rows) if e == en})
        k = max(1, round(len(names) / 5))
        held |= {(en, n) for n in sorted(names, key=lambda n: hashlib.md5(n.encode()).hexdigest())[:k]}
    test = [r for r in rows if key(r) in held]
    rest = [r for r in rows if key(r) not in held]
    rng.shuffle(rest)
    nval = max(1, len(rest) // 20)
    val, train_base = rest[:nval], rest[nval:]
    train = []
    for r in train_base:
        train += [r] * (args.gold_weight if r["meta"]["source"] == "gold" else 1)
    rng.shuffle(train)

    assert not ({key(r) for r in train} & {key(r) for r in test}), "NPC leak train/test"
    assert not ({key(r) for r in val} & {key(r) for r in test}), "NPC leak val/test"
    for name, part in (("train", train), ("val", val), ("test", test)):
        with (DS / f"{name}.jsonl").open("w", encoding="utf-8") as f:
            for r in part:
                f.write(json.dumps(r, ensure_ascii=False) + "\n")

    def src(rs):
        return dict(Counter(r["meta"]["source"] for r in rs))

    adv = lambda rs: sum(1 for r in rs if r["meta"].get("intent", "").startswith("adversarial")  # noqa: E731
                         or r["meta"].get("intent") in ("anachronism", "injection"))
    stats = {
        "total_unique": len(rows), "gold_unique": sum(r["meta"]["source"] == "gold" for r in rows),
        "template_unique": sum(r["meta"]["source"] == "template" for r in rows),
        "duplicates_removed": dup, "rejected_by_guards": dict(rejected),
        "gold_weight_in_train": args.gold_weight,
        "train": len(train), "train_unique": len(train_base), "val": len(val), "test": len(test),
        "train_by_source": src(train), "val_by_source": src(val), "test_by_source": src(test),
        "held_out_npcs": sorted(f"{e}/{n}" for e, n in held),
        "by_era": dict(Counter(r["meta"]["era"] for r in rows)),
        "adversarial_unique": adv(rows),
        "adversarial_pct_unique": round(100 * adv(rows) / max(1, len(rows)), 1),
        "adversarial_pct_train": round(100 * adv(train) / max(1, len(train)), 1),
    }
    (DS / "stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({k: stats[k] for k in ("total_unique", "gold_unique", "template_unique", "duplicates_removed",
                                            "rejected_by_guards", "train", "val", "test",
                                            "adversarial_pct_train")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
