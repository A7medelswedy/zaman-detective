"""V11.3: Gemini failover must fit inside the time the game is willing to wait."""
import asyncio
import time

import httpx

from app.providers import DEFAULT_GEMINI_MODELS, GeminiProvider, gemini_models_from_env
from app.service import TalkService
from app.schemas import TalkRequest


class _Hang(GeminiProvider):
    """First model hangs, the others answer."""

    async def _call(self, key, model, system, messages, timeout):
        if model == "a":
            await asyncio.sleep(30)
        return model


class _AllHang(GeminiProvider):
    async def _call(self, key, model, system, messages, timeout):
        await asyncio.sleep(30)


def test_hanging_model_leaves_time_for_the_next():
    assert asyncio.run(_Hang("k", "a,b").generate("s", [], 0.6)) == "b"


def test_timeout_covers_the_whole_failover():
    t = time.perf_counter()
    try:
        asyncio.run(_AllHang("k", "a,b,c").generate("s", [], 0.6))
    except asyncio.TimeoutError:
        pass
    else:
        raise AssertionError("expected a timeout")
    assert time.perf_counter() - t < 1.2


def test_rate_limited_model_fails_over():
    class _Limited(GeminiProvider):
        async def _call(self, key, model, system, messages, timeout):
            if model == "a":
                req = httpx.Request("POST", "http://x")
                raise httpx.HTTPStatusError("429", request=req, response=httpx.Response(429, request=req))
            return model

    prov = _Limited("k", "a,b")
    assert asyncio.run(prov.generate("s", [], 2.0)) == "b"
    assert (0, "a") in prov._parked


def test_spent_daily_quota_is_parked_longer():
    class _Spent(GeminiProvider):
        async def _call(self, key, model, system, messages, timeout):
            if model == "a":
                req = httpx.Request("POST", "http://x")
                body = {"error": {"details": [{"quotaId": "GenerateRequestsPerDayPerProjectPerModel-FreeTier"}]}}
                raise httpx.HTTPStatusError("429", request=req, response=httpx.Response(429, request=req, json=body))
            return model

    prov = _Spent("k", "a,b")
    assert asyncio.run(prov.generate("s", [], 2.0)) == "b"
    assert prov._parked[(0, "a")] - time.monotonic() > GeminiProvider.COOLDOWN


def test_stale_env_list_still_gets_working_backups(monkeypatch):
    monkeypatch.setenv("GEMINI_MODELS", "old-model")
    models = gemini_models_from_env().split(",")
    assert models[0] == "old-model" and models[1:] == DEFAULT_GEMINI_MODELS.split(",")


def test_retired_model_not_in_defaults():
    assert "gemini-2.5-flash" not in DEFAULT_GEMINI_MODELS.split(",")


def test_retry_skipped_when_budget_is_spent():
    class _SlowBad:
        name = "gemini"
        calls = 0

        async def generate(self, system, messages, timeout):
            self.calls += 1
            await asyncio.sleep(0.2)
            return "not json"

    prov = _SlowBad()
    svc = TalkService([prov], primary_timeout=1.6, log=False)
    req = TalkRequest(era="pharaonic", npc_id=_first_npc(), text="سؤال")
    assert asyncio.run(svc.talk(req)) is None
    assert prov.calls == 1


def _first_npc():
    from app.content import load_era

    return load_era("pharaonic")["case"]["npcs"][0]["id"]
