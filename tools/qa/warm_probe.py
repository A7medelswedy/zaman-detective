"""V15.1: measure the first question to each NPC, cold vs after TalkService.warm (needs llama-server on :8081).

Usage: python tools/qa/warm_probe.py [cold_era] [warm_era]   (about 1-2 minutes; prints one line per turn)
Cold era: first question to each NPC with nothing cached. Warm era: warm() first, then the same question.
"""
import asyncio
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.content import load_era  # noqa: E402
from app.providers import LocalProvider  # noqa: E402
from app.schemas import TalkRequest  # noqa: E402
from app.service import TalkService  # noqa: E402

Q = "احكيلي إيه اللي حصل؟"


async def first_turns(svc, era_id):
    out = []
    for npc in load_era(era_id)["case"]["npcs"]:
        t = time.perf_counter()
        res = await svc.talk(TalkRequest(era=era_id, npc_id=npc["id"], text=Q))
        out.append((npc["id"], round((time.perf_counter() - t) * 1000), res[1] if res else "bank"))
    return out


async def main(cold_era, warm_era):
    svc = TalkService([LocalProvider("http://127.0.0.1:8081/v1")], log=False)
    for npc, ms, src in await first_turns(svc, cold_era):
        print(f"cold {cold_era}/{npc}: {ms} ms ({src})")
    t = time.perf_counter()
    n = await svc.warm(warm_era)
    print(f"warm {warm_era}: {n} prompts in {round((time.perf_counter() - t) * 1000)} ms (background in the game)")
    for npc, ms, src in await first_turns(svc, warm_era):
        print(f"warmed {warm_era}/{npc}: {ms} ms ({src})")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    asyncio.run(main(*(sys.argv[1:3] if len(sys.argv) > 2 else ("prehistoric", "pharaonic"))))
