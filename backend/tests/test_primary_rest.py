"""V14.4: a failing primary is rested, so the fallback answers inside the game's wait time."""
import asyncio

from app.providers import MockProvider
from app.schemas import TalkRequest
from app.service import TalkService


class Dead:
    name = "gemini"
    calls = 0

    async def generate(self, system, messages, timeout):
        self.calls += 1
        raise TimeoutError()


def test_primary_is_skipped_after_a_failure():
    dead = Dead()
    service = TalkService([dead, MockProvider()], log=False)
    for text in ("من أنت؟", "ماذا رأيت؟"):
        res = asyncio.run(service.talk(TalkRequest(era="prehistoric", npc_id="kabo", text=text)))
        assert res and res[1] == "mock"
    assert dead.calls == 1
