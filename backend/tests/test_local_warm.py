"""V15.1: prompt-cache warm-up, the local-only time budget, and the v2 model / slot settings."""
import asyncio
import json
from pathlib import Path

from fastapi.testclient import TestClient

from app import local_server, main
from app.content import load_era
from app.prompt import build_messages
from app.providers import LocalProvider
from app.schemas import TalkRequest
from app.service import TOTAL_BUDGET_S, TalkService

ERA = load_era("pharaonic")


class _Local(LocalProvider):
    def __init__(self, fail_warm=False):
        super().__init__("http://x/v1")
        self.warmed, self.timeouts, self.fail_warm = [], [], fail_warm

    async def warm(self, system, messages, timeout=30.0):
        if self.fail_warm:
            raise RuntimeError("server down")
        self.warmed.append(system)

    async def generate(self, system, messages, timeout, schema=None):
        self.timeouts.append(timeout)
        return json.dumps({"say": "اسأل بوضوح يا غريب.", "mood": "calm"}, ensure_ascii=False)


def test_warm_prefills_the_same_system_prompt_the_first_turn_uses():
    prov = _Local()
    n = asyncio.run(TalkService([prov], log=False).warm("pharaonic"))
    npcs = ERA["case"]["npcs"]
    assert n == len(npcs[:7]) == len(prov.warmed)
    req = TalkRequest(era="pharaonic", npc_id=npcs[0]["id"], text="كنت فين؟")
    assert prov.warmed[0] == build_messages(ERA, npcs[0], req)[0]


def test_warm_never_raises_and_skips_providers_without_a_cache():
    class _Cloud:
        name = "gemini"

    assert asyncio.run(TalkService([_Cloud()], log=False).warm("pharaonic")) == 0
    assert asyncio.run(TalkService([_Local(fail_warm=True)], log=False).warm("pharaonic")) == 0
    assert asyncio.run(TalkService([_Local()], log=False).warm("no_such_era")) == 0


def test_local_only_chain_gets_the_whole_budget():
    prov = _Local()
    req = TalkRequest(era="pharaonic", npc_id=ERA["case"]["npcs"][0]["id"], text="كنت فين؟")
    asyncio.run(TalkService([prov], primary_timeout=6.0, log=False).talk(req))
    assert prov.timeouts[0] == TOTAL_BUDGET_S - 0.5


def test_warm_endpoint_returns_at_once(monkeypatch):
    prov = _Local()
    monkeypatch.setenv("LOCAL_AUTOSTART", "0")  # a test must never start llama-server
    monkeypatch.setattr(main, "service", TalkService([prov], log=False))
    c = TestClient(main.app)  # no `with`: the lifespan (local_server.ensure) does not run
    r = c.post("/npc/warm", json={"era": "pharaonic", "allowed": {}, "broken_lie_ids": []})
    assert r.status_code == 200 and r.json() == {"status": "warming"}
    assert c.post("/npc/warm", json={"era": "Bad Era"}).status_code == 422


def test_server_uses_one_slot_per_npc_and_prefers_v2():
    args = local_server.server_args(Path("llama-server.exe"), 8081)
    assert args[args.index("-np") + 1] == str(local_server.SLOTS)
    assert local_server.SLOTS >= max(len(load_era(e)["case"]["npcs"]) for e in ("prehistoric", "pharaonic", "fatimid"))
    assert int(args[args.index("-c") + 1]) == local_server.SLOTS * local_server.CTX_PER_SLOT
    v3 = local_server.MODELS / "zaman-npc-1p5b-v3-q8_0.gguf"
    v2 = local_server.MODELS / "zaman-npc-1p5b-v2-q8_0.gguf"
    if v3.is_file():
        assert local_server.MODEL_FILE == v3  # V24: v3 won the comparison
    elif v2.is_file():
        assert local_server.MODEL_FILE == v2


def test_v20_gpu_is_opt_out_and_cpu_build_gets_no_gpu_flags(monkeypatch, tmp_path):
    from pathlib import Path

    from app import local_server

    monkeypatch.setenv("LOCAL_GPU", "0")
    b = local_server.find_binary()
    assert b is None or b.parent.name != "bin-gpu"
    assert local_server.gpu_device(Path(tmp_path) / "bin" / "llama-server.exe") == ""
    assert "-ngl" not in local_server.server_args(Path(tmp_path) / "bin" / "llama-server.exe", 8081)
    monkeypatch.setenv("LOCAL_GPU", "1")
    monkeypatch.setenv("LOCAL_GPU_DEVICE", "Vulkan9")
    args = local_server.server_args(Path(tmp_path) / "bin-gpu" / "llama-server.exe", 8081)
    assert args[-4:] == ["--device", "Vulkan9", "-ngl", "99"]
