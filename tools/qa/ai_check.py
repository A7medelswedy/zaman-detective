"""QA: asks every configured AI layer once and prints who answered. Prints names and error types, never keys.

Usage: C:/venvs/zaman/Scripts/python.exe tools/qa/ai_check.py   (spends one request per layer)
"""
import asyncio
import sys
import time
from pathlib import Path

from dotenv import load_dotenv

backend = Path(__file__).resolve().parents[2] / "backend"
sys.path.insert(0, str(backend))
load_dotenv(backend / ".env")

from app import guards, local_server  # noqa: E402
from app.content import find_npc, load_era  # noqa: E402
from app.prompt import build_messages  # noqa: E402
from app.providers import build_chain  # noqa: E402
from app.schemas import TalkRequest  # noqa: E402


async def main() -> None:
    print("local server:", local_server.ensure())
    req = TalkRequest(era="pharaonic", npc_id="senenmut", text="فين كنت وقت الغروب؟")
    era = load_era(req.era)
    npc = find_npc(era, req.npc_id)
    system, msgs = build_messages(era, npc, req)
    for p in build_chain():
        t = time.perf_counter()
        try:
            raw = await p.generate(system, msgs, 30.0)
            reply = guards.parse_reply(raw)
            result = "schema" if reply is None else (guards.check(reply, era, npc, req) or "pass")
        except Exception as e:
            code = getattr(getattr(e, "response", None), "status_code", "")
            result = f"error {type(e).__name__} {code}"
        print(f"{p.name:10s} {result:28s} {time.perf_counter() - t:5.1f} s  ({len(system)} prompt chars)")


asyncio.run(main())
