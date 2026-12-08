"""V16.2 NPC brain on the backend side: memory/meters reach the prompt, actions are filtered, the cache
keys on the stance. The rules themselves live in the client (game/scripts/ai/npc_brain.gd)."""
import asyncio
import json

from app import guards
from app.content import find_npc, load_era
from app.prompt import build_system
from app.schemas import Meters, NPCReply, TalkRequest
from app.service import TalkService, state_hash
from app import local_prompt

ERA = load_era("pharaonic")
NPC = find_npc(ERA, "senenmut")


def _req(**kw) -> TalkRequest:
    base = {"era": "pharaonic", "npc_id": "senenmut", "text": "كنت فين امبارح؟"}
    base.update(kw)
    return TalkRequest(**base)


def test_bad_action_is_dropped_not_the_reply():
    r = NPCReply.model_validate({"say": "أهلا", "action": {"type": "reveal_culprit", "id": "x"}})
    assert r.say == "أهلا" and r.action is None
    r2 = NPCReply.model_validate({"say": "أهلا", "action": "offer_hint"})
    assert r2.action is None
    ok = NPCReply.model_validate({"say": "أهلا", "action": {"type": "show_nervous"}})
    assert ok.action is not None and ok.action.type == "show_nervous"


def test_filter_action_keeps_only_allowed_tokens():
    reply = NPCReply.model_validate({"say": "بص هناك", "action": {"type": "point_to_clue_id", "id": "c_dice"}})
    assert guards.filter_action(reply, _req(allowed_actions=["refuse"])).action is None
    assert guards.filter_action(reply, _req(allowed_actions=["point_to_clue_id:c_lamp_oil"])).action is None
    kept = guards.filter_action(reply, _req(allowed_actions=["refuse", "point_to_clue_id:c_dice"]))
    assert kept.action is not None and kept.action.id == "c_dice"


def test_prompt_carries_memory_meters_and_actions():
    req = _req(memory=["اتهمك 1 مرة."], meters=Meters(trust=-3, fear=2, stance="hostile"), allowed_actions=["refuse"])
    sysmsg = build_system(ERA, NPC, req)
    assert "اتهمك 1 مرة." in sysmsg
    assert "قافل بقك" in sysmsg and "خوف 2" in sysmsg
    assert "الأفعال المسموحة: refuse" in sysmsg
    small = local_prompt.compact_system(ERA, NPC, req, "ask_alibi")
    assert "زعلان" in small and "اتهمك" in small


def test_no_brain_fields_keeps_old_prompt():
    assert "حالتك" not in build_system(ERA, NPC, _req())


def test_stance_changes_the_cache_key():
    calm = _req(meters=Meters(stance="neutral"))
    angry = _req(meters=Meters(trust=-4, stance="hostile"))
    assert state_hash(calm) != state_hash(angry)


def test_memory_is_bounded():
    req = _req(memory=["x" * 400])
    assert len(req.memory[0]) == 160


class _Proposer:
    name = "gemini"

    def __init__(self, action):
        self.action = action
        self.model, self.used_model, self.used_key, self.keys = "m", "m", "1/1", ["k"]

    async def generate(self, system, messages, timeout):
        return json.dumps({"say": "ماعرفش حاجة يا غريب.", "mood": "nervous", "action": self.action}, ensure_ascii=False)


def test_service_drops_unallowed_action_end_to_end():
    svc = TalkService([_Proposer({"type": "offer_hint"})], log=False)
    reply, _ = asyncio.run(svc.talk(_req(allowed_actions=["refuse", "show_nervous"])))
    assert reply.action is None
    svc2 = TalkService([_Proposer({"type": "show_nervous"})], log=False)
    reply2, _ = asyncio.run(svc2.talk(_req(allowed_actions=["refuse", "show_nervous"])))
    assert reply2.action is not None and reply2.action.type == "show_nervous"
