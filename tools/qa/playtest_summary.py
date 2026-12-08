"""Summarise a playthrough run (V14.4). Usage: python tools/qa/playtest_summary.py docs/screens/playtest5"""
import collections
import json
import statistics
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
rows = []
for line in (Path(sys.argv[1]) / "events.jsonl").read_text(encoding="utf-8").splitlines():
    rows.append(json.loads(line))

replies = [r for r in rows if r["kind"] == "reply"]
layers = collections.Counter(r["layer"] or r["source"] for r in replies)
print("replies", len(replies), dict(layers))
if replies:
    ms = sorted(r["ms"] for r in replies)
    print("reply ms: median", statistics.median(ms), "p95", ms[int(len(ms) * 0.95) - 1], "max", ms[-1])
for phase in dict.fromkeys(r["phase"] for r in rows):
    shots = [r for r in rows if r["phase"] == phase and r["kind"] == "shot"]
    times = [r["t"] for r in rows if r["phase"] == phase]
    if shots:
        print(phase, "secs", round(max(times) - min(times)), "shots", len(shots),
              "fps min/median", min(s["fps"] for s in shots[1:] or shots), statistics.median(s["fps"] for s in shots),
              "worst_ms", max(s["worst_ms"] for s in shots), "silent shots", sum(s["audio"] == 0 for s in shots))
says = collections.Counter(r["say"] for r in replies)
print("repeated lines:")
for say, n in says.most_common(8):
    if n > 2:
        print(f"  {n}x {say[:90]}")
print("sample online lines:")
for r in [r for r in replies if r["source"] == "online"][:14]:
    print(f"  [{r['layer']}] {r['npc']}: {r['q'][:30]} -> {r['say'][:150]}".replace("\n", " / "))
