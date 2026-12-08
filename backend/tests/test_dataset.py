import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import gen_dataset as g  # noqa: E402
from app import guards  # noqa: E402
from app.content import find_npc, load_era  # noqa: E402
from app.schemas import TalkRequest  # noqa: E402


def test_build_split_and_guards(tmp_path):
    import random

    rng = random.Random(1)
    exs = []
    for en in g.ERAS:
        era = load_era(en)
        for npc, req, kind, want in list(g.scenarios(en, era, rng))[:150]:
            raw = g.template_reply(en, era, npc, req, kind, want, rng)
            rep = guards.parse_reply(raw)
            assert rep is not None
            assert guards.check(rep, era, npc, req) is None
            exs.append(g.make_example("sys", req, raw, en, npc, kind, "template", "heuristic:pass"))
    g.split(exs, tmp_path, rng)
    train = {json.loads(line)["meta"]["npc"] for line in (tmp_path / "train.jsonl").read_text(encoding="utf-8").splitlines()}
    test = {json.loads(line)["meta"]["npc"] for line in (tmp_path / "test.jsonl").read_text(encoding="utf-8").splitlines()}
    assert test and not (train & test)  # held-out NPCs are unseen in train
