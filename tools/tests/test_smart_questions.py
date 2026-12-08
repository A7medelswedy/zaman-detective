"""V20 «سؤال ذكي»: the bonus-fact data must point at real main-case NPCs and stay clean."""
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import validator  # noqa: E402


def _eras():
    return {f.stem: validator.load_era(f) for f in sorted((ROOT / "content" / "eras").glob("*.yaml"))}


def _doc():
    return yaml.safe_load((ROOT / "content" / "smart_questions.yaml").read_text(encoding="utf-8"))


def test_shipped_data_is_valid():
    assert validator.check_smart_questions(_doc(), _eras()) == []


def test_every_main_npc_covered():
    doc, eras = _doc(), _eras()
    for era_id, era in eras.items():
        ids = {n["id"] for n in era["fallback_case"]["npcs"]}
        assert ids == set(doc["eras"][era_id]), era_id


def test_rejects_unknown_npc_and_empty_patterns():
    doc = {"reward_coins": 2, "eras": {"fatimid": {"ghost": {"patterns": [], "line_ar": "س", "note_ar": "س"}}}}
    errs = validator.check_smart_questions(doc, _eras())
    assert any("not a main-case npc" in e for e in errs)
    assert any("patterns" in e for e in errs)
