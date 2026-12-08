"""V3.7 item data validation."""
import copy
import sys
from pathlib import Path

import pytest
import yaml

TOOLS = Path(__file__).resolve().parents[1]
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
import validator  # noqa: E402

ERAS = ["prehistoric", "pharaonic", "fatimid"]


def _load(era):
    items = yaml.safe_load((ROOT / "content" / "items" / f"{era}.yaml").read_text(encoding="utf-8"))
    return items, validator.load_era(ROOT / "content" / "eras" / f"{era}.yaml")


@pytest.mark.parametrize("era", ERAS)
def test_items_valid(era):
    items, data = _load(era)
    assert validator.check_items(items, data) == []


def test_common_valid():
    doc = yaml.safe_load((ROOT / "content" / "items" / "common.yaml").read_text(encoding="utf-8"))
    assert validator.check_items(doc) == []


def test_missing_item_route_breaks_two_paths_rule():
    items, data = _load("pharaonic")
    items = copy.deepcopy(items)
    items["items"] = [i for i in items["items"] if i.get("grants_clue") != "c_dice"]
    assert any("2-paths" in e and "c_dice" in e for e in validator.check_items(items, data))


def test_bad_reference_and_tool_uses():
    items, data = _load("pharaonic")
    items = copy.deepcopy(items)
    items["items"][0]["sources"][0]["where"] = "nobody"
    for i in items["items"]:
        if i["id"] == "tool_wedjat":
            i["uses"] = 0
    errs = validator.check_items(items, data)
    assert any("unknown" in e for e in errs)
    assert any("uses" in e for e in errs)
