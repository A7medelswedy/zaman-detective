"""GeminiProvider fails over across a comma-separated model list (unknown id -> skip for good, quota -> cool down)."""
import asyncio

import httpx

from app import providers
from app.providers import GeminiProvider


def _fake_client(calls, codes):
    class FakeClient:
        def __init__(self, *a, **k):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *a):
            return False

        async def post(self, url, json=None, headers=None):
            model = url.split("/models/")[1].split(":")[0]
            calls.append(model)
            ok = {"candidates": [{"content": {"parts": [{"text": '{"say": "x"}'}]}}]}
            return httpx.Response(codes.get(model, 200), request=httpx.Request("POST", url), json=ok)

    return FakeClient


def _talk(p):
    return asyncio.run(p.generate("sys", [{"role": "user", "content": "hi"}], 5))


def test_skips_unknown_and_quota_models_then_sticks_to_the_good_one(monkeypatch):
    calls: list[str] = []
    monkeypatch.setattr(providers.httpx, "AsyncClient", _fake_client(calls, {"bad": 404, "quota": 429}))
    p = GeminiProvider("k", "bad, quota ,good")
    assert _talk(p) == '{"say": "x"}'
    assert calls == ["bad", "quota", "good"]
    assert p.used_model == "good"
    calls.clear()
    _talk(p)
    assert calls == ["good"]  # 404 skipped for good, 429 cooling down
    assert p.used_models == {"good": 2}


def test_single_model_still_works(monkeypatch):
    calls: list[str] = []
    monkeypatch.setattr(providers.httpx, "AsyncClient", _fake_client(calls, {}))
    p = GeminiProvider("k", "only-one")
    _talk(p)
    assert calls == ["only-one"] and p.model == "only-one"


def test_auth_error_does_not_try_other_models(monkeypatch):
    calls: list[str] = []
    monkeypatch.setattr(providers.httpx, "AsyncClient", _fake_client(calls, {"a": 403}))
    p = GeminiProvider("k", "a,b")
    try:
        _talk(p)
        raise AssertionError("expected HTTPStatusError")
    except httpx.HTTPStatusError:
        pass
    assert calls == ["a"]


def test_all_models_dead_raises(monkeypatch):
    calls: list[str] = []
    monkeypatch.setattr(providers.httpx, "AsyncClient", _fake_client(calls, {"a": 404, "b": 429}))
    p = GeminiProvider("k", "a,b")
    try:
        _talk(p)
        raise AssertionError("expected HTTPStatusError")
    except httpx.HTTPStatusError:
        pass


def test_thinking_field_rejected_with_400_is_retried_without_it(monkeypatch):
    seen = []

    class FakeClient:
        def __init__(self, *a, **k):
            pass

        async def __aenter__(self):
            return self

        async def __aexit__(self, *a):
            return False

        async def post(self, url, json=None, headers=None):
            has = "thinkingConfig" in json["generationConfig"]
            seen.append(has)
            ok = {"candidates": [{"finishReason": "STOP", "content": {"parts": [{"text": "{}"}]}}]}
            return httpx.Response(400 if has else 200, request=httpx.Request("POST", url), json=ok)

    monkeypatch.setattr(providers.httpx, "AsyncClient", FakeClient)
    p = GeminiProvider("k", "m")
    assert _talk(p) == "{}"
    assert seen == [True, False]
    _talk(p)
    assert seen[2:] == [False]  # remembered: no thinking field for this model any more
    assert p.finish_reasons == {"STOP": 2}
