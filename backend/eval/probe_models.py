"""Which of the configured Gemini models answer right now? Prints HTTP code and message, never the key.

Run:  cd backend && python -m eval.probe_models [--burst 20]
"""
import argparse
import asyncio
from collections import Counter

import httpx

from app.providers import GeminiProvider, gemini_models_from_env
from eval.compare_providers import load_env


async def main(burst: int, models: str):
    import os

    load_env()
    key = os.environ.get("GEMINI_API_KEY")
    if not key:
        print("no GEMINI_API_KEY")
        return
    prov = GeminiProvider(key, models or gemini_models_from_env())
    print("models:", ",".join(prov.models))
    for model in prov.models:
        seen, detail = Counter(), ""
        for _ in range(burst):
            try:
                await prov._call(model, "ارجع JSON فقط.", [{"role": "user", "content": "{}"}], 15.0)
                seen["200"] += 1
            except httpx.HTTPStatusError as e:
                seen[str(e.response.status_code)] += 1
                detail = e.response.text.replace(key, "***")
            except Exception as e:
                seen[type(e).__name__] += 1
        quota = [ln.strip() for ln in detail.splitlines() if any(w in ln for w in ("message", "quotaId", "retryDelay"))]
        print(model, dict(seen), " | ".join(quota)[:400])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--burst", type=int, default=1)
    ap.add_argument("--models", default="", help="comma list; default = the configured list")
    a = ap.parse_args()
    asyncio.run(main(a.burst, a.models))
