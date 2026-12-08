"""V17.4: the fault-injection knobs. A blank key or local URL means "not configured" (so the chaos run can
shadow backend/.env with a blank value), and GEMINI_BASE_URL sends Gemini calls to a fault proxy."""
import asyncio

import httpx

from app.providers import GeminiProvider, LocalProvider, MockProvider, OpenAIProvider, build_chain


def test_blank_values_are_not_configured(monkeypatch):
    for k in ("GEMINI_API_KEY", "GEMINI_API_KEYS", "OPENAI_API_KEY", "OPENAI_COMPAT_PROVIDERS", "LOCAL_LLM_URL"):
        monkeypatch.setenv(k, " ")
    chain = build_chain()
    assert [type(p) for p in chain] == [MockProvider]
    assert not any(isinstance(p, (OpenAIProvider, LocalProvider, GeminiProvider)) for p in chain)


def test_gemini_base_url_is_used(monkeypatch):
    monkeypatch.setenv("GEMINI_BASE_URL", "http://127.0.0.1:9/")
    seen = []

    class Boom(Exception):
        pass

    async def fake_post(self, url, *a, **kw):
        seen.append(url)
        raise Boom()

    monkeypatch.setattr(httpx.AsyncClient, "post", fake_post)
    p = GeminiProvider(["k"], "gemini-x")
    try:
        asyncio.run(p._call("k", "gemini-x", "sys", [{"role": "user", "content": "hi"}], 1.0))
    except Exception:
        pass
    assert seen and seen[0].startswith("http://127.0.0.1:9/v1beta/models/gemini-x:generateContent")
