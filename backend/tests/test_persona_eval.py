"""V16.3: the persona eval samples deterministically, builds a complete judge prompt, and summarizes correctly."""
import asyncio

import yaml

from eval import persona_eval as pe


def _voices():
    return yaml.safe_load((pe.ROOT / "content/voices.yaml").read_text(encoding="utf-8"))


def test_every_bank_npc_has_a_voice_sheet():
    voices = _voices()
    items = pe.bank_items(pe.ROOT / "game/data/offline", 50)
    missing = {i["npc"] for i in items} - set(voices["npcs"])
    assert not missing, missing
    for npc in {i["npc"] for i in items}:
        v = voices["npcs"][npc]
        for k in ("era", "register", "habits", "favourite_words", "never_says", "how_lies", "anachronism", "rudeness"):
            assert v.get(k), f"{npc} lacks {k}"


def test_bank_sample_is_deterministic_and_covers_all_npcs():
    a = pe.bank_items(pe.ROOT / "game/data/offline", 4)
    b = pe.bank_items(pe.ROOT / "game/data/offline", 4)
    assert a == b
    assert len({i["npc"] for i in a}) >= 18
    assert all(i["say"] and i["probe"] for i in a)


def test_judge_prompt_contains_sheet_and_line():
    voices = _voices()
    item = pe.bank_items(pe.ROOT / "game/data/offline", 1)[0]
    p = pe.judge_prompt(item, voices)
    assert item["say"] in p and voices["npcs"][item["npc"]]["register"] in p
    assert "{" not in p.split("ارجع JSON")[0]  # every placeholder filled


class _FakeJudge:
    async def generate(self, system, messages, timeout):
        return '```json\n{"in_character": 4, "era_ok": true, "problem": ""}\n```'


def test_judge_all_and_summary():
    voices = _voices()
    items = pe.bank_items(pe.ROOT / "game/data/offline", 1)[:5]
    rows = asyncio.run(pe.judge_all(items, voices, _FakeJudge()))
    s = pe.summarize(rows)
    assert s["judged"] == 5 and s["in_character_mean"] == 4 and s["era_ok_pct"] == 100.0
