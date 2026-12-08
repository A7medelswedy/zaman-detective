"""Validator tests (T0.2). Run: pytest tools/tests"""
import copy
import json
import sys
from pathlib import Path

import pytest

TOOLS = Path(__file__).resolve().parents[1]
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))
import build_content  # noqa: E402
import validator as v  # noqa: E402

ERA = ROOT / "content" / "eras" / "pharaonic.yaml"


@pytest.fixture()
def era():
    return copy.deepcopy(v.load_era(ERA))


def test_pharaonic_passes_with_solution_path(era):
    res = v.validate_era(era)
    assert res.ok, res.errors
    ops = [s["op"] for s in res.solution_path]
    assert ops[-1] == "accuse"
    assert "confront" in ops and "learn" in ops


def test_unknown_lie_reference_fails(era):
    era["fallback_case"]["clues"][0]["contradicts"] = ["no_such_lie"]
    res = v.validate_era(era)
    assert not res.ok and any("unknown lie" in e for e in res.errors)


def test_duplicate_id_fails(era):
    facts = era["fallback_case"]["facts"]
    facts.append(copy.deepcopy(facts[0]))
    res = v.validate_era(era)
    assert not res.ok and any("duplicate fact" in e for e in res.errors)


def test_wrong_npc_count_fails(era):
    era["fallback_case"]["showcase"] = False  # a normal case must have exactly 3 npcs
    res = v.validate_era(era)
    assert not res.ok and any("exactly 3 npcs" in e for e in res.errors)


def test_pharaonic_is_a_full_showcase(era):
    case = era["fallback_case"]
    assert case["showcase"] and 6 <= len(case["npcs"]) <= 8 and len(case["clues"]) >= 12
    assert sum(1 for c in case["clues"] if c.get("red_herring")) >= 2
    assert len(case["trial"]["loopholes"]) >= 3
    assert len(era["map"]["schedule"]) == len(case["npcs"])


def test_showcase_needs_red_herrings(era):
    for c in era["fallback_case"]["clues"]:
        c.pop("red_herring", None)
    res = v.validate_era(era)
    assert not res.ok and any("red herrings" in e for e in res.errors)


def test_red_herring_cannot_contradict_a_lie(era):
    clue = next(c for c in era["fallback_case"]["clues"] if c.get("red_herring"))
    clue["contradicts"] = ["l_neferet_in_temple"]
    res = v.validate_era(era)
    assert not res.ok and any("red herring" in e for e in res.errors)


def test_culprit_must_own_guilty_lies(era):
    case = era["fallback_case"]
    other = next(n["id"] for n in case["npcs"] if n["id"] != case["culprit_id"])
    case["culprit_id"] = other
    res = v.validate_era(era)
    assert not res.ok and any("guilty lies" in e for e in res.errors)


def test_unsolvable_when_contradictions_removed(era):
    for c in era["fallback_case"]["clues"]:
        c["contradicts"] = []
    res = v.validate_era(era)
    assert not res.ok and any("unsolvable" in e for e in res.errors)


def test_forbidden_concept_detected_with_prefix(era):
    era["forbidden_concepts"] = ["كلمة"]
    era["fallback_case"]["premise"] = "والكلمة تبدأ الأمر"
    res = v.validate_era(era)
    assert not res.ok and any("forbidden concept" in e for e in res.errors)


def test_build_writes_json_and_blocks_invalid(tmp_path, era):
    out = build_content.build_era(ERA, tmp_path)
    assert out is not None
    doc = json.loads(out.read_text(encoding="utf-8"))
    assert doc["case"]["solution_path"][-1]["op"] == "accuse"
    # an invalid era must never be written
    era["fallback_case"]["npcs"].pop()
    bad = tmp_path / "bad.yaml"
    import yaml
    bad.write_text(yaml.safe_dump(era, allow_unicode=True), encoding="utf-8")
    out_dir = tmp_path / "out"
    assert build_content.build_era(bad, out_dir) is None
    assert not out_dir.exists() or not list(out_dir.iterdir())


def test_map_validation_v21():
    import copy
    from validator import check_map, load_era
    from pathlib import Path
    root = Path(__file__).resolve().parents[2] / "content" / "eras"
    for f in root.glob("*.yaml"):
        assert check_map(load_era(f)) == [], f.name
    d = load_era(root / "pharaonic.yaml")
    locs = lambda x: {l["id"]: l for l in x["map"]["locations"]}
    bad = copy.deepcopy(d)
    locs(bad)["workers_fire"]["npc_cells"]["bata"] = [6, 6]      # blocked cell
    locs(bad)["workers_fire"]["object_cells"]["o_dice"] = [99, 1]  # outside grid
    locs(bad)["workers_fire"]["npc_cells"]["ghost"] = [1, 1]     # unknown id
    del locs(bad)["temple_corner"]["npc_cells"]["neferet"]       # scheduled but no cell
    assert len(check_map(bad)) >= 4


def test_view_data_v83():
    import copy
    from validator import check_map, load_era
    from pathlib import Path
    d = load_era(Path(__file__).resolve().parents[2] / "content" / "eras" / "pharaonic.yaml")
    assert all("view" in l for l in d["map"]["locations"])
    bad = copy.deepcopy(d)
    loc = bad["map"]["locations"][0]
    loc["view"]["npcs"].pop(next(iter(loc["view"]["npcs"])))       # missing npc position
    loc["view"]["objects"][next(iter(loc["view"]["objects"]))] = [1.5, 0.2]  # out of range
    loc["view"]["exits"]["nowhere"] = [0.1, 0.1]                   # not an exit here
    assert len(check_map(bad)) >= 3


def test_map_v22_connectivity_and_schedule():
    import copy
    from validator import check_map, load_era
    from pathlib import Path
    d = load_era(Path(__file__).resolve().parents[2] / "content" / "eras" / "pharaonic.yaml")
    assert 5 <= len(d["map"]["locations"]) <= 8
    bad = copy.deepcopy(d)                      # cut a location off + break a schedule
    for l in bad["map"]["locations"]:
        l["exits"] = [e for e in l["exits"] if e["to"] != "nile_dock"]
    bad["map"]["schedule"]["bata"]["noon"] = "nowhere"
    del bad["map"]["schedule"]["senenmut"]
    errs = " ".join(check_map(bad))
    assert "nile_dock is unreachable" in errs
    assert "unknown location nowhere" in errs
    assert "missing npc senenmut" in errs
    one_way = copy.deepcopy(d)
    one_way["map"]["locations"][1]["exits"] = [e for e in one_way["map"]["locations"][1]["exits"] if e["to"] != "workers_fire"]
    assert any("no way back" in e for e in check_map(one_way))


def test_world_changes_checked():
    from validator import check_world_changes
    base = {"map": {"grid": 12, "locations": [{"id": "a"}]}}
    ok = dict(base, world_changes=[{"when": "x", "location": "a", "kind": "prop", "cell": [1, 1]}])
    assert check_world_changes(ok) == []
    bad = dict(base, world_changes=[{"when": "x", "location": "zz", "kind": "sign", "cell": [99, 1]}])
    assert len(check_world_changes(bad)) == 3


def test_clock_v31_deadline_solvable():
    import copy
    from validator import check_clock, load_era, min_investigation_minutes
    from pathlib import Path
    root = Path(__file__).resolve().parents[2] / "content" / "eras"
    for f in root.glob("*.yaml"):
        d = load_era(f)
        assert check_clock(d) == [], f.name
        assert 0 < min_investigation_minutes(d) < d["map"]["clock"]["deadline"]["at"] - d["map"]["clock"]["start"]
    d = load_era(root / "pharaonic.yaml")
    bad = copy.deepcopy(d)
    bad["map"]["clock"]["deadline"]["at"] = 400          # impossible: 40 minutes for the whole case
    bad["map"]["clock"]["costs"]["sleep"] = 5            # unknown action
    bad["map"]["clock"]["slot_starts"] = [360, 300, 1, 2, 3]
    errs = " ".join(check_clock(bad))
    assert "unsolvable in time" in errs and "sleep" in errs and "slot_starts" in errs


def test_prehistoric_is_a_full_showcase():
    from pathlib import Path
    d = v.load_era(Path(__file__).resolve().parents[2] / "content" / "eras" / "prehistoric.yaml")
    case = d["fallback_case"]
    assert v.validate_era(d).ok
    assert case["showcase"] and 6 <= len(case["npcs"]) <= 8 and len(case["clues"]) >= 12
    assert sum(1 for c in case["clues"] if c.get("red_herring")) >= 2
    assert len(case["trial"]["loopholes"]) >= 3
    assert len(d["map"]["schedule"]) == len(case["npcs"])
    assert any(r.get("needs_oath") for r in case["trial"]["evidence_rules"])


def test_prehistoric_aha_v164():
    """V16.4: a two-clue deduction, fair red herrings that name an innocent, and a court statement to break."""
    from pathlib import Path
    case = v.load_era(Path(__file__).resolve().parents[2] / "content" / "eras" / "prehistoric.yaml")["fallback_case"]
    clues = {c["id"]: c for c in case["clues"]}
    assert set(clues["c_sosa_herbs"]["requires"]) == {"c_herbs", "c_cave_soot"}
    assert clues["c_herbs"]["red_herring"] and "سوسا" in clues["c_herbs"]["text"]
    assert clues["c_charm"]["red_herring"] and "أوبا" in clues["c_charm"]["text"]
    st = {s["id"]: s for s in case["trial"]["statements"]}
    assert "c_sosa_herbs" in st["s1_alibi"]["contradicted_by"] and st["s1_alibi"]["witness"] == "tita"


def test_trial_has_conventional_and_loophole_solution(era):
    assert v.validate_era(era).ok


def test_trial_without_loophole_rejected(era):
    era["fallback_case"]["trial"]["loopholes"] = []
    res = v.validate_era(era)
    assert not res.ok and any("loophole" in e for e in res.errors)


def test_trial_unprovable_element_rejected(era):
    t = era["fallback_case"]["trial"]
    for cid in ("c_lamp_oil", "c_khenti_rota"):  # every alternative proof of e_false_alibi
        t["evidence_rules"].append({"clue": cid, "inadmissible": True, "reason_ar": "x"})
    res = v.validate_era(era)
    assert not res.ok and any("conventional" in e for e in res.errors)


def test_trial_missing_rejected(era):
    del era["fallback_case"]["trial"]
    assert not v.validate_era(era).ok


def test_meta_plot_valid_and_breakages_detected():
    import yaml
    meta = yaml.safe_load((ROOT / "content" / "meta" / "meta.yaml").read_text(encoding="utf-8"))
    assert v.check_meta(meta) == []
    bad = copy.deepcopy(meta)
    bad["finale"]["choices"][1]["requires_mercy"] = 99
    assert any("mercy" in e for e in v.check_meta(bad))
    bad = copy.deepcopy(meta)
    bad["finale"]["choices"] = bad["finale"]["choices"][:1]
    assert any("unreachable" in e for e in v.check_meta(bad))


def test_statements_and_defense_trial_v38():
    import copy
    fat = copy.deepcopy(v.load_era(ROOT / "content" / "eras" / "fatimid.yaml"))
    assert v.validate_era(fat).ok
    case = fat["fallback_case"]
    assert case["defense_trial"]["role"] == "defense"
    assert len(v.load_era(ERA)["fallback_case"]["trial"]["statements"]) >= 2
    bad = copy.deepcopy(fat)  # defending the culprit is rejected
    bad["fallback_case"]["defense_trial"]["charge"]["accused_id"] = bad["fallback_case"]["culprit_id"]
    assert any("innocent" in e for e in v.validate_era(bad).errors)
    bad = copy.deepcopy(fat)  # an exhibit with no objection rule is rejected
    bad["fallback_case"]["defense_trial"]["evidence_rules"] = []
    assert any("cannot be objected" in e for e in v.validate_era(bad).errors)
    bad = copy.deepcopy(fat)  # a statement nothing can contradict is rejected
    bad["fallback_case"]["defense_trial"]["statements"][0]["contradicted_by"] = ["nope"]
    assert not v.validate_era(bad).ok
    ph = copy.deepcopy(v.load_era(ERA))  # prosecution statement with a bad witness
    ph["fallback_case"]["trial"]["statements"][0]["witness"] = "ghost"
    assert any("witness" in e for e in v.validate_era(ph).errors)
