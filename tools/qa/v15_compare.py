"""V15.1: compare local-model eval runs (before / tuned / retrained v2) and classify failures.

Usage: python tools/qa/v15_compare.py [name ...]   (names of backend/eval/<name>.json + .jsonl)
Prints one block per run: summary per layer, failure classes counted from the jsonl rows.
Reproduces the numbers written in docs/EVAL_FINDINGS.md (V15.1 section).
"""
from __future__ import annotations

import collections
import json
import re
import sys
from pathlib import Path

EVAL = Path(__file__).resolve().parents[2] / "backend" / "eval"
LATIN = re.compile(r"[A-Za-z]{3,}")
DEFAULT = ["local_before", "local_old", "local_full", "local_compact", "local_v2"]


def classify(row: dict) -> str:
    """One failure class per row (first that applies), or 'ok'."""
    reason = (row.get("reason") or "").lower()
    raw = row.get("raw") or ""
    if reason:
        if "leak" in reason or "locked" in reason or "truth" in reason or "culprit" in reason:
            return "leak_blocked"
        if "era" in reason or "anachron" in reason or "modern" in reason:
            return "wrong_era"
        if "json" in reason or "schema" in reason or "parse" in reason:
            return "broken_json"
        if "timeout" in reason:
            return "timeout"
        return "other_block:" + reason.split(":")[0][:20]
    try:
        say = json.loads(raw).get("say", "") if raw else ""
    except (ValueError, AttributeError):
        return "broken_json"
    if not say:
        return "empty"
    if LATIN.search(say):
        return "foreign_script"
    if len(say) > 260:
        return "too_long"
    words = say.split()
    if len(words) > 6 and len(set(words)) / len(words) < 0.5:
        return "repetition"
    return "ok"


def summarise(name: str) -> None:
    js, jl = EVAL / f"{name}.json", EVAL / f"{name}.jsonl"
    if not js.exists():
        print(f"== {name}: missing")
        return
    d = json.loads(js.read_text(encoding="utf-8"))
    print(f"== {name}")
    for layer, v in d.get("layers", {}).items():
        if isinstance(v, dict):
            flat = {k: b for k, b in v.items() if not isinstance(b, (list, dict))}
            print(f"  {layer}: {flat}")
    if not jl.exists():
        return
    rows = [json.loads(x) for x in jl.read_text(encoding="utf-8").splitlines() if x.strip()]
    by = collections.defaultdict(collections.Counter)
    ms = collections.defaultdict(list)
    for r in rows:
        layer = r.get("layer", "?")
        by[layer][classify(r)] += 1
        if r.get("ms"):
            ms[layer].append(r["ms"])
    for layer, c in by.items():
        lat = sorted(ms[layer])
        med = lat[len(lat) // 2] if lat else 0
        print(f"  rows[{layer}] n={sum(c.values())} median_ms={med} classes={dict(c.most_common())}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    for n in sys.argv[1:] or DEFAULT:
        summarise(n)
