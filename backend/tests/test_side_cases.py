"""V11.2: the backend resolves the active case, so side cases are prompted and guarded with their own data."""
import asyncio
import json

import pytest

from app import guards
from app.content import fact_text, find_npc, for_case, load_era
from app.prompt import build_system
from app.schemas import NPCReply, TalkRequest
from app.service import TalkService

ERAS = ["prehistoric", "pharaonic", "fatimid"]
SIDES = [(e, c["id"]) for e in ERAS for c in load_era(e)["cases"][1:]]


def _setup(era_id, case_id):
    """The side case, one of its NPCs and a fact of it that this NPC may reveal."""
    era = for_case(load_era(era_id), case_id)
    main_ids = {f["id"] for f in load_era(era_id)["case"]["facts"]}
    npc, fid = next((n, f) for n in era["case"]["npcs"] for f in n.get("knows", []) if f not in main_ids)
    req = TalkRequest(era=era_id, npc_id=npc["id"], case_id=case_id, text="x", allowed_fact_ids=[fid])
    return era, npc, fid, req


@pytest.mark.parametrize("era_id,case_id", SIDES)
def test_side_fact_passes_in_its_case_and_is_rejected_on_main(era_id, case_id):
    era, npc, fid, req = _setup(era_id, case_id)
    reply = NPCReply(say=fact_text(era, fid), revealed_fact_ids=[fid])
    assert guards.check(reply, era, npc, req) is None
    main = load_era(era_id)
    main_npc = find_npc(main, npc["id"])
    assert main_npc is not None
    assert guards.check(reply, main, main_npc, req) == f"locked_fact:{fid}"


@pytest.mark.parametrize("era_id,case_id", SIDES)
def test_prompt_uses_the_side_case(era_id, case_id):
    era, npc, fid, req = _setup(era_id, case_id)
    system = build_system(era, npc, req)
    assert fact_text(era, fid) in system
    assert era["case"]["premise"].strip() in system
    assert load_era(era_id)["case"]["premise"].strip() not in system


def test_case_resolution_defaults_and_unknown():
    era = load_era("prehistoric")
    assert for_case(era, None) is era
    assert for_case(era, "prehistoric_main") is era
    assert for_case(era, "nope") is None
    assert era["case"]["id"] == "prehistoric_main"  # the cached era is never mutated


class _Echo:
    name = "mock"

    def __init__(self, raw):
        self.raw = raw

    async def generate(self, system, msgs, timeout):
        return self.raw


def test_service_answers_side_case_and_cache_is_per_case():
    era_id, case_id = SIDES[0]
    era, _npc, fid, req = _setup(era_id, case_id)
    raw = json.dumps({"say": fact_text(era, fid), "revealed_fact_ids": [fid]}, ensure_ascii=False)
    svc = TalkService([_Echo(raw)], log=False)
    assert asyncio.run(svc.talk(req)) is not None
    # same words and state on the main case: neither served from the side-case cache nor accepted
    assert asyncio.run(svc.talk(req.model_copy(update={"case_id": None}))) is None
    assert asyncio.run(svc.talk(req.model_copy(update={"case_id": "nope"}))) is None
