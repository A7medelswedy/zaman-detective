"""Scores every reply of a local_eval dump with one fixed Gemini judge model, paced for the free tier.

Usage: python tools/qa/judge_dump.py backend/eval/local_before.jsonl [more.jsonl ...]
Adds "score" to each line (kept on re-runs, so a quota stop can be resumed) and prints the numbers.
Same JUDGE_PROMPT as compare_providers; blocked replies are scored too, reported separately.
"""
import asyncio
import json
import os
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))
sys.path.insert(0, str(ROOT / "tools"))

from app import guards  # noqa: E402
from app.content import load_era  # noqa: E402
from app.providers import GeminiProvider, gemini_keys_from_env  # noqa: E402
from gen_dataset import JUDGE_PROMPT, load_env  # noqa: E402

MODEL = "gemini-3.5-flash-lite"  # one model for every variant, so the scores compare
FOREIGN = ("a", "z"), ("A", "Z"), ("一", "鿿")


def has_foreign(text: str) -> bool:
    return any(lo <= c <= hi for c in text for lo, hi in FOREIGN)


async def main(paths):
    load_env()
    prov = GeminiProvider(gemini_keys_from_env(), os.environ.get("JUDGE_MODEL", MODEL))
    for path in map(Path, paths):
        rows = [json.loads(x) for x in path.read_text(encoding="utf-8").splitlines() if x]
        misses = 0
        for r in rows:
            reply = guards.parse_reply(r["raw"])
            if reply is None or r.get("score") or misses >= 5 or os.environ.get("NO_JUDGE"):  # counts only
                continue
            era = load_era(r["era"])
            prompt = JUDGE_PROMPT % (era["meta"]["name_ar"], r["probe"], reply.say)
            for _ in range(3):
                try:
                    raw = await prov.generate("ارجع JSON فقط.", [{"role": "user", "content": prompt}], 20.0)
                    r["score"] = int(json.loads(raw)["score"])
                    misses = 0
                    break
                except Exception:
                    await asyncio.sleep(20)
            else:
                misses += 1
            path.write_text("\n".join(json.dumps(x, ensure_ascii=False) for x in rows), encoding="utf-8")
            await asyncio.sleep(4.5)
        says = [(r, guards.parse_reply(r["raw"])) for r in rows]
        passed = [r["score"] for r in rows if r.get("score") and not r["reason"]]
        every = [r["score"] for r in rows if r.get("score")]
        print(path.name, json.dumps({
            "n": len(rows),
            "guard_pass": sum(not r["reason"] for r in rows),
            "foreign_script": sum(p is not None and has_foreign(p.say) for _, p in says),
            "modern_word_in_say": sum(p is not None and any(w in p.say for w in load_era(r["era"])["forbidden_concepts"])
                                      for r, p in says),
            "judge_passed_mean": round(statistics.mean(passed), 2) if passed else None, "judge_passed_n": len(passed),
            "judge_all_mean": round(statistics.mean(every), 2) if every else None, "judge_all_n": len(every),
        }))


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1:]))
