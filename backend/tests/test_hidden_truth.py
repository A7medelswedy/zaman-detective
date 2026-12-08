from app import guards
from app.content import fact_text, load_era
from app.schemas import NPCReply, TalkRequest

ERA = load_era("prehistoric")
LIE = next(l for l in ERA["case"]["lies"] if l["id"] == "l_oba_slept")
NPC = next(n for n in ERA["case"]["npcs"] if n["id"] == LIE["npc_id"])


def _check(allowed):
    reply = NPCReply.model_validate({"say": fact_text(ERA, LIE["hides_fact"]), "mood": "calm",
                                     "revealed_fact_ids": [], "used_lie_ids": [], "anachronism_reaction": False})
    req = TalkRequest(era="prehistoric", npc_id=NPC["id"], text="احكيلي", allowed_fact_ids=allowed, broken_lie_ids=[])
    return guards.check(reply, ERA, NPC, req, semantic=False)


def test_locked_hidden_fact_is_blocked():
    assert _check([]) is not None


def test_engine_allowed_fact_passes():
    assert _check([LIE["hides_fact"]]) is None
