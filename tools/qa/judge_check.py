"""One judge call, printing why it fails (HTTP code and quota name only; never the key)."""
import asyncio
import os
import sys

import judge_dump as jd


async def main():
    jd.load_env()
    for model in sys.argv[1:] or [jd.MODEL]:
        prov = jd.GeminiProvider(jd.gemini_keys_from_env(), os.environ.get("JUDGE_MODEL", model))
        try:
            await prov.generate("ارجع JSON فقط.", [{"role": "user", "content": '{"score": 3} رجع ده'}], 20.0)
            print(model, "ok")
        except Exception as e:
            r = getattr(e, "response", None)
            text = r.text if r is not None else ""
            print(model, type(e).__name__, getattr(r, "status_code", ""), "per-day" if "PerDay" in text else "")


asyncio.run(main())
