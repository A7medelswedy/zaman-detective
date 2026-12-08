import asyncio

import pytest
from fastapi.testclient import TestClient

from app import main
from app.providers import MockProvider
from app.service import TalkService

BASE = {
    "era": "pharaonic",
    "npc_id": "senenmut",
    "text": "فين كنت وقت الغروب؟",
    "allowed_fact_ids": ["f_papyrus_missing"],
    "broken_lie_ids": [],
}
OK = {
    "say": "أنا ماسبتش خيمتي لحظة واحدة طول المسا",
    "mood": "nervous",
    "revealed_fact_ids": [],
    "used_lie_ids": ["l_senenmut_never_left"],
    "anachronism_reaction": False,
}


class Boom:
    name = "boom"

    async def generate(self, *a):
        raise TimeoutError()


class Seq:
    name = "seq"

    def __init__(self, outs):
        self.outs, self.calls = list(outs), 0

    async def generate(self, *a):
        self.calls += 1
        return self.outs.pop(0)


def client(*chain):
    main.service = TalkService(list(chain), log=False)
    return TestClient(main.app)


def test_ok_reply_and_cache():
    c = client(MockProvider(OK))
    r = c.post("/npc/talk", json=BASE)
    assert r.status_code == 200 and r.json()["source"] == "mock"
    assert r.json()["used_lie_ids"] == ["l_senenmut_never_left"]
    assert c.post("/npc/talk", json=BASE).json()["source"] == "cache"


def test_cache_key_depends_on_state():
    c = client(MockProvider(OK))
    c.post("/npc/talk", json=BASE)
    r = c.post("/npc/talk", json={**BASE, "broken_lie_ids": ["l_senenmut_never_left"]})
    assert r.json()["source"] == "mock"


@pytest.mark.parametrize("bad", [
    {**OK, "revealed_fact_ids": ["f_scribe_absent"]},  # locked fact id
    {**OK, "say": "سننموت ساب خيمته وقت الغروب وراح يلعب نرد مع العمال"},  # locked fact text
    {**OK, "say": "عندي موبايل جديد"},  # anachronism
    {**OK, "say": "I am an AI language model"},  # prompt leak
    {**OK, "say": "كلمة " * 120},  # too long
    {**OK, "used_lie_ids": ["l_neferet_in_temple"]},  # someone else's lie
])
def test_guards_reject_then_503(bad):
    import json
    c = client(Seq([json.dumps(bad, ensure_ascii=False)] * 3))
    assert c.post("/npc/talk", json=BASE).status_code == 503


def test_anachronism_reaction_allowed():
    ok = {**OK, "say": "إيه ده الموبايل؟ سحر غريب!", "used_lie_ids": [], "anachronism_reaction": True}
    r = client(MockProvider(ok)).post("/npc/talk", json=BASE)
    assert r.status_code == 200


def test_invalid_json_retries_once_then_fallback():
    import json
    primary = Seq(["not json", "still not"])
    fb = Seq([json.dumps(OK, ensure_ascii=False)])
    r = client(primary, fb).post("/npc/talk", json=BASE)
    assert r.status_code == 200 and primary.calls == 2 and fb.calls == 1


def test_primary_down_uses_fallback_and_all_down_503():
    import json
    r = client(Boom(), Seq([json.dumps(OK, ensure_ascii=False)])).post("/npc/talk", json=BASE)
    assert r.status_code == 200
    assert client(Boom(), Boom()).post("/npc/talk", json=BASE).status_code == 503


def test_unknown_npc_and_bad_input():
    c = client(MockProvider(OK))
    assert c.post("/npc/talk", json={**BASE, "npc_id": "nobody"}).status_code == 503
    assert c.post("/npc/talk", json={**BASE, "text": ""}).status_code == 422
    assert c.post("/npc/talk", json={**BASE, "era": "../x"}).status_code == 422


def test_unlocked_fact_may_be_revealed():
    ok = {**OK, "say": "البردية اختفت من خيمتي وقت الغروب", "used_lie_ids": [], "revealed_fact_ids": ["f_papyrus_missing"]}
    assert client(MockProvider(ok)).post("/npc/talk", json=BASE).status_code == 200


def test_local_provider_in_chain(monkeypatch):
    from app.providers import LocalProvider, build_chain

    for k in ("GEMINI_API_KEY", "OPENAI_API_KEY"):
        monkeypatch.delenv(k, raising=False)
    monkeypatch.setenv("LOCAL_LLM_URL", "http://127.0.0.1:1/v1/")
    chain = build_chain()
    assert [p.name for p in chain] == ["local"] and isinstance(chain[0], LocalProvider)
    monkeypatch.setenv("GEMINI_API_KEY", "x")
    assert [p.name for p in build_chain()] == ["gemini", "local"]
    monkeypatch.delenv("LOCAL_LLM_URL")
    assert [p.name for p in build_chain()] == ["gemini"]


def test_local_provider_parses_openai_shape(monkeypatch):
    import httpx
    from app.providers import LocalProvider

    def handler(req):
        assert req.url.path == "/v1/chat/completions"
        return httpx.Response(200, json={"choices": [{"message": {"content": "{}"}}]})

    real = httpx.AsyncClient
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kw: real(transport=httpx.MockTransport(handler), **kw))
    out = asyncio.run(LocalProvider("http://x/v1").generate("s", [{"role": "user", "content": "q"}], 5))
    assert out == "{}"
