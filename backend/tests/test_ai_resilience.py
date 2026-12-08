"""V14.5: key rotation and parking, compat providers, chain order, local autostart. All network is mocked."""
import asyncio
import os

import httpx
import pytest

from app import local_server, providers
from app.providers import GeminiProvider, MockProvider, OpenAICompatProvider, build_chain
from app.schemas import TalkRequest
from app.service import TalkService

ENV = ("GEMINI_API_KEY", "GEMINI_API_KEYS", "OPENAI_API_KEY", "OPENAI_COMPAT_PROVIDERS", "LOCAL_LLM_URL",
       "PRIMARY_PROVIDER", "FALLBACK_PROVIDER", "T_KEY")
MSG = [{"role": "user", "content": "hi"}]
GEM_OK = {"candidates": [{"content": {"parts": [{"text": "{}"}]}}]}
CHAT_OK = {"choices": [{"message": {"content": "{}"}}]}
MINUTE = {"error": {"details": [{"quotaId": "GenerateRequestsPerMinutePerProjectPerModel"}]}}
DAY = {"error": {"details": [{"quotaId": "GenerateRequestsPerDayPerProjectPerModel"}]}}


@pytest.fixture(autouse=True)
def clean_env(monkeypatch):
    for k in ENV:
        monkeypatch.delenv(k, raising=False)


def fake_http(monkeypatch, handler):
    """handler(url, headers) -> (status, json); it may also raise."""

    class Client:
        def __init__(self, *a, **k):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *a):
            return False

        async def post(self, url, json=None, headers=None):
            status, data = handler(url, headers or {}, json)
            return httpx.Response(status, request=httpx.Request("POST", url), json=data)

    monkeypatch.setattr(providers.httpx, "AsyncClient", Client)


def fake_gemini(monkeypatch, by_key):
    calls = []

    def handler(url, headers, body):
        key = headers["x-goog-api-key"]
        calls.append((key, url.split("/models/")[1].split(":")[0]))
        return by_key.get(key, (200, GEM_OK))

    fake_http(monkeypatch, handler)
    return calls


def ask(p):
    return asyncio.run(p.generate("s", MSG, 5))


def test_keys_come_from_both_variables_without_duplicates(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEYS", " a, b ,a")
    monkeypatch.setenv("GEMINI_API_KEY", "c")
    assert providers.gemini_keys_from_env() == ["a", "b", "c"]


def test_keys_rotate_round_robin(monkeypatch):
    calls = fake_gemini(monkeypatch, {})
    p = GeminiProvider(["a", "b", "c"], "m")
    for _ in range(4):
        ask(p)
    assert [k for k, _ in calls] == ["a", "b", "c", "a"]


def test_429_tries_the_next_key_before_the_next_model_and_parks_it(monkeypatch):
    calls = fake_gemini(monkeypatch, {"a": (429, MINUTE)})
    p = GeminiProvider(["a", "b"], "m1,m2")
    ask(p)
    assert calls == [("a", "m1"), ("b", "m1")]
    assert 0 < p._parked[(0, "m1")] - providers.time.monotonic() <= 60
    calls.clear()
    ask(p)
    ask(p)
    assert calls == [("b", "m1"), ("b", "m1")]


def test_daily_quota_parks_for_an_hour_then_fails_at_once(monkeypatch):
    calls = fake_gemini(monkeypatch, {"a": (429, DAY)})
    p = GeminiProvider("a", "m")
    with pytest.raises(httpx.HTTPStatusError):
        ask(p)
    assert p._parked[(0, "m")] - providers.time.monotonic() > 3500
    assert p.status()["keys_alive"] == 0
    with pytest.raises(RuntimeError):
        ask(p)
    assert len(calls) == 1


@pytest.mark.parametrize("answer", [(403, {}), (400, {"error": {"status": "API_KEY_INVALID"}})])
def test_dead_key_is_dropped_and_the_other_one_answers(monkeypatch, answer):
    calls = fake_gemini(monkeypatch, {"a": answer})
    p = GeminiProvider(["a", "b"], "m1,m2")
    for _ in range(3):
        assert ask(p) == "{}"
    assert [k for k, _ in calls].count("a") == 1
    assert p.status() == {"keys": 2, "keys_alive": 1, "keys_rejected": 1}


def test_compat_config_and_chain_order(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEYS", "g")
    monkeypatch.setenv("T_KEY", "k")
    monkeypatch.setenv("LOCAL_LLM_URL", "http://127.0.0.1:1/v1")
    monkeypatch.setenv(
        "OPENAI_COMPAT_PROVIDERS",
        '[{"name":"groq","base_url":"https://x/v1/","key_env":"T_KEY","model":"m"},'
        '{"name":"nokey","base_url":"https://y/v1","key_env":"MISSING","model":"m"},{"name":"broken"}]',
    )
    chain = build_chain()
    assert [p.name for p in chain] == ["gemini", "groq", "local"]
    assert chain[1].base_url == "https://x/v1"
    monkeypatch.setenv("OPENAI_API_KEY", "o")
    assert [p.name for p in build_chain()] == ["gemini", "groq", "openai", "local"]
    monkeypatch.setenv("OPENAI_COMPAT_PROVIDERS", "not json")
    assert [p.name for p in build_chain()] == ["gemini", "openai", "local"]
    monkeypatch.setenv("PRIMARY_PROVIDER", "local")
    assert [p.name for p in build_chain()] == ["local", "gemini", "openai"]


def test_compat_sends_the_key_and_parks_on_429(monkeypatch):
    seen = []

    def handler(url, headers, body):
        seen.append((url, headers.get("Authorization")))
        return 429, {}

    fake_http(monkeypatch, handler)
    p = OpenAICompatProvider("groq", "https://x/v1", "m", "k")
    with pytest.raises(httpx.HTTPStatusError):
        ask(p)
    with pytest.raises(RuntimeError):
        ask(p)
    assert seen == [("https://x/v1/chat/completions", "Bearer k")] and not p.available()


def test_compat_retries_without_json_mode_and_drops_a_rejected_key(monkeypatch):
    codes = iter([400, 200, 401])
    json_mode = []

    def handler(url, headers, body):
        json_mode.append("response_format" in body)
        return next(codes), CHAT_OK

    fake_http(monkeypatch, handler)
    p = OpenAICompatProvider("x", "https://x/v1", "m", "k")
    assert ask(p) == "{}"
    with pytest.raises(httpx.HTTPStatusError):
        ask(p)
    assert json_mode == [True, False, False] and p.rejected


def test_timeouts_fall_through_the_whole_chain():
    budgets = []

    class Slow:
        def __init__(self, name):
            self.name = name

        async def generate(self, system, messages, timeout):
            budgets.append(timeout)
            raise httpx.ReadTimeout("slow")

    service = TalkService([Slow("gemini"), Slow("groq"), MockProvider()], log=False)
    res = asyncio.run(service.talk(TalkRequest(era="prehistoric", npc_id="kabo", text="من أنت؟")))
    assert res and res[1] == "mock"
    assert budgets[1] < 8.0  # time is left for the layer behind
    service = TalkService([Slow("gemini"), Slow("local")], log=False)
    assert asyncio.run(service.talk(TalkRequest(era="prehistoric", npc_id="kabo", text="ماذا رأيت؟"))) is None


def test_primary_leaves_the_local_layer_enough_time():
    budgets = []

    class Slow:
        def __init__(self, name):
            self.name = name

        async def generate(self, system, messages, timeout):
            budgets.append(timeout)
            raise httpx.ReadTimeout("slow")

    service = TalkService([Slow("gemini"), Slow("local")], primary_timeout=8.0, log=False)
    asyncio.run(service.talk(TalkRequest(era="prehistoric", npc_id="kabo", text="who are you?")))
    assert budgets[0] == pytest.approx(5.0)


def test_local_autostart_starts_once_and_never_for_a_remote_host(monkeypatch, tmp_path):
    started = []
    model = tmp_path / "m.gguf"
    model.write_bytes(b"x")
    monkeypatch.setattr(local_server, "is_alive", lambda url, timeout=0.8: False)
    monkeypatch.setattr(local_server, "find_binary", lambda: tmp_path / "llama-server.exe")
    monkeypatch.setattr(local_server, "MODEL_FILE", model)
    monkeypatch.setattr(local_server, "_last_start", -local_server.RETRY_S)
    monkeypatch.setattr(local_server.subprocess, "Popen", lambda args, **k: started.append(args))
    monkeypatch.delenv("LOCAL_AUTOSTART", raising=False)
    monkeypatch.setenv("LOCAL_LLM_URL", "http://10.0.0.5:8081/v1")
    assert local_server.ensure() == "unavailable" and not started
    monkeypatch.delenv("LOCAL_LLM_URL")
    assert local_server.ensure() == "starting"
    assert local_server.ensure() == "starting" and len(started) == 1
    assert os.environ["LOCAL_LLM_URL"] == local_server.DEFAULT_URL
    os.environ.pop("LOCAL_LLM_URL")  # set by the code under test, so monkeypatch will not undo it
