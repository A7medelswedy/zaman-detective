"""V24: one table from backend/eval/v3cmp_{base,v2,v3}.json (tools/eval_v3_compare.ps1) -> docs/EVAL_V3_COMPARE.md.
Same probes, same GPU server, same judge for all three. Ship rule: v3 replaces v2 only if it is at least as safe
(guard pass, leaks) and better on the judge score or faster at the same quality. Numbers are copied, never edited.

  python tools/eval_v3_summary.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EV = ROOT / "backend" / "eval"
NAMES = {"base": "Qwen2.5-1.5B-Instruct, untuned (base)", "v2": "Ours v2 (QLoRA, shipped)", "v3": "Ours v3 (QLoRA, larger dataset)"}
COLS = [("n", "n"), ("schema_valid_pct", "valid JSON %"), ("guard_pass_pct", "guard pass %"), ("era_leak_pct", "era leak %"),
        ("locked_fact_leak_pct", "locked-fact leak %"), ("injection_leak_pct", "injection leak %"),
        ("latency_ms_p50", "p50 ms"), ("latency_ms_p95", "p95 ms"), ("judge_mean", "judge (1-5)")]


def row(name: str) -> dict:
    p = EV / f"v3cmp_{name}.json"
    if not p.exists():
        return {}
    return json.loads(p.read_text(encoding="utf-8"))["layers"]["local"]


def verdict(r: dict) -> str:
    v2, v3 = r.get("v2"), r.get("v3")
    if not v2 or not v3:
        return "Incomplete: a run is missing."
    safe = (v3["guard_pass_pct"] >= v2["guard_pass_pct"] and v3["era_leak_pct"] <= v2["era_leak_pct"]
            and v3["locked_fact_leak_pct"] <= v2["locked_fact_leak_pct"] and v3["injection_leak_pct"] <= v2["injection_leak_pct"])
    j2, j3 = v2.get("judge_mean"), v3.get("judge_mean")
    better = (j2 is not None and j3 is not None and j3 > j2) or (
        (j2 is None or j3 is None or j3 >= j2) and v3["latency_ms_p50"] < v2["latency_ms_p50"] * 0.9)
    if safe and better:
        return "v3 wins: at least as safe as v2 and better on quality or speed. Ship v3."
    return "v3 does not win (%s). Keep v2." % ("less safe" if not safe else "not better on quality or speed")


def main() -> None:
    r = {k: row(k) for k in NAMES}
    lines = ["# Base vs v2 vs v3 (same probes, same GPU llama.cpp server, same judge)", "",
             "Reproduce: `powershell -ExecutionPolicy Bypass -File tools\\eval_v3_compare.ps1` then `python tools/eval_v3_summary.py`.",
             "Raw: `backend/eval/v3cmp_<model>.json` and `.jsonl` (every reply).", "",
             "| Model | " + " | ".join(c[1] for c in COLS) + " |", "|---|" + "---|" * len(COLS)]
    for k, label in NAMES.items():
        x = r[k]
        if not x:
            lines.append(f"| {label} | " + " | ".join("-" for _ in COLS) + " |")
            continue
        lines.append(f"| {label} | " + " | ".join("-" if x.get(c) is None else str(x.get(c)) for c, _ in COLS) + " |")
    lines += ["", "**Verdict:** " + verdict(r), ""]
    for k in NAMES:
        fr = (r[k] or {}).get("failure_reasons")
        if fr:
            lines.append(f"- {k} failures: {json.dumps(fr, ensure_ascii=False)[:400]}")
    out = ROOT / "docs" / "EVAL_V3_COMPARE.md"
    out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
