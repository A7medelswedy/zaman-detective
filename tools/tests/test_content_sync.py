"""game/data must be exactly what content/*.yaml compiles to, or the next build silently drops content."""
import json
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import build_content  # noqa: E402


@pytest.mark.parametrize("era", ["prehistoric", "pharaonic", "fatimid"])
def test_compiled_era_matches_source(era, tmp_path):
    built = build_content.build_era(ROOT / "content" / "eras" / f"{era}.yaml", tmp_path)
    assert built is not None, "validation failed"
    committed = ROOT / "game" / "data" / "eras" / f"{era}.json"
    assert json.loads(built.read_text(encoding="utf-8")) == json.loads(committed.read_text(encoding="utf-8"))


@pytest.mark.parametrize("era", ["prehistoric", "pharaonic", "fatimid"])
def test_no_unfilled_placeholder(era):
    assert "%s" not in (ROOT / "game" / "data" / "eras" / f"{era}.json").read_text(encoding="utf-8")
