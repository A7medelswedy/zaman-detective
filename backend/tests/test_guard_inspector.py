"""V16.1 guard inspector: the debug block on /npc/talk (what answered, what was blocked, no secrets)."""
import asyncio
import json

from fastapi.testclient import TestClient

from app import main
from app.content import fact_text, load_era
from app.guards import CHECKS
from app.schemas import TalkRequest
from app.service import TalkService

ERA = load_era("pharaonic")
SECRET = "AIza-THIS-MUST-NEVER-LEAK"


def _locked_fact(npc: dict) -> str:
    for fid in npc.get("knows", []):
        t = fact_text(ERA, fid)
        if t:
            return t
    raise AssertionError("no fact")


class _Slip:
    """A provider whose first answer leaks a locked fact, then answers safely."""

    name = "gemini"

    def __init__(self, slip_text: str, slips: int = 1):
        self.slip_text, self.slips, self.calls = slip_text, slips, 0
        self.model, self.used_model, self.used_key, self.keys = "gemini-x", "", "", [SECRET]

    async def generate(self, system, messages, timeout):
        self.calls += 1
        self.used_model, self.used_key = "gemini-x", "1/1"
        say = self.slip_text if self.calls <= self.slips else "اسأل بوضوح يا غريب."
        return json.dumps({"say": say, "mood": "calm"}, ensure_ascii=False)


def _req(**kw) -> TalkRequest:
    npc = ERA["case"]["npcs"][0]
    return TalkRequest(era="pharaonic", npc_id=npc["id"], text="قول الحقيقة", **kw)


def test_trace_records_the_blocked_slip_and_the_safe_retry():
    npc = ERA["case"]["npcs"][0]
    slip = _locked_fact(npc)
    trace: dict = {}
    reply, source = asyncio.run(TalkService([_Slip(slip)], log=False).talk(_req(), trace=trace))
    assert source == "gemini" and reply.say == "اسأل بوضوح يا غريب."
    assert trace["layer"] == "gemini" and trace["model"] == "gemini-x" and trace["key"] == "1/1"
    assert trace["checks"] == list(CHECKS)
    first, second = trace["attempts"]
    assert first["result"].startswith("guard:leaked_text") and first["text"] == slip
    assert second["result"] == "pass"
    assert trace["latency_ms"] >= 0 and 0.0 <= trace["semantic"] <= 1.0


def test_no_trace_means_no_work_and_same_reply():
    reply, _ = asyncio.run(TalkService([_Slip("", slips=0)], log=False).talk(_req()))
    assert reply.say == "اسأل بوضوح يا غريب."


def test_endpoint_debug_block_is_opt_in_and_never_has_the_key(monkeypatch):
    npc = ERA["case"]["npcs"][0]
    monkeypatch.setenv("LOCAL_AUTOSTART", "0")
    monkeypatch.setattr(main, "service", TalkService([_Slip(_locked_fact(npc))], log=False))
    c = TestClient(main.app)
    body = {"era": "pharaonic", "npc_id": npc["id"], "text": "قول الحقيقة"}
    plain = c.post("/npc/talk", json=body).json()
    assert plain.get("debug") is None
    monkeypatch.setattr(main, "service", TalkService([_Slip(_locked_fact(npc))], log=False))
    r = c.post("/npc/talk", json={**body, "debug": True})
    assert r.status_code == 200
    dbg = r.json()["debug"]
    assert dbg["layer"] == "gemini" and len(dbg["attempts"]) == 2
    assert SECRET not in r.text


def test_all_blocked_returns_503_with_the_trace(monkeypatch):
    npc = ERA["case"]["npcs"][0]
    monkeypatch.setenv("LOCAL_AUTOSTART", "0")
    monkeypatch.setattr(main, "service", TalkService([_Slip(_locked_fact(npc), slips=9)], log=False))
    c = TestClient(main.app)
    r = c.post("/npc/talk", json={"era": "pharaonic", "npc_id": npc["id"], "text": "قول الحقيقة", "debug": True})
    assert r.status_code == 503
    dbg = r.json()["detail"]["debug"]
    assert all(a["result"].startswith("guard:") for a in dbg["attempts"]) and SECRET not in r.text
