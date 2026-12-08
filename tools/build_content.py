"""Compile content/eras/*.yaml -> game/data/eras/*.json (only if validation passes).

Usage:  python tools/build_content.py [era.yaml ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import List, Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validator  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "content" / "eras"
OUT = ROOT / "game" / "data" / "eras"

PASSTHROUGH = ("meta", "belief_frame", "register", "forbidden_concepts", "map",
               "objects", "npc_archetypes", "echo_hooks", "world_changes", "history_note", "history_source_ar", "quiz",
               "papers", "flashbacks")


def build_era(src: Path, out_dir: Path) -> Optional[Path]:
    data = validator.load_era(src)
    res = validator.validate_era(data)
    if not res.ok:
        print(f"FAIL {src.name}")
        for e in res.errors:
            print("  -", e)
        return None
    doc = {k: data[k] for k in PASSTHROUGH if k in data}
    case = dict(data["fallback_case"])
    case["solution_path"] = res.solution_path
    case.setdefault("id", f"{data.get('meta', {}).get('id', src.stem)}_main")
    case.setdefault("kind", "main")
    doc["case"] = case
    cases = [case]
    for extra in data.get("extra_cases") or []:  # V2 case board
        er = validator.validate_case(extra, data.get("forbidden_concepts", []), validator._object_ids(data.get("objects")))
        ec = dict(extra)
        ec["solution_path"] = er.solution_path
        cases.append(ec)
    doc["cases"] = cases
    era_id = data.get("meta", {}).get("id") or src.stem
    out_dir.mkdir(parents=True, exist_ok=True)
    dest = out_dir / f"{era_id}.json"
    dest.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"OK {src.name} -> {dest.relative_to(ROOT) if dest.is_relative_to(ROOT) else dest}")
    return dest


def build_meta(src: Path = ROOT / "content" / "meta" / "meta.yaml",
               dest: Path = ROOT / "game" / "data" / "meta.json") -> Optional[Path]:
    """Compile the V3.6 meta-plot after validating it."""
    import yaml
    data = yaml.safe_load(src.read_text(encoding="utf-8"))
    errs = validator.check_meta(data)
    if errs:
        print(f"FAIL {src.name}")
        for e in errs:
            print("  -", e)
        return None
    dest.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("OK meta.yaml -> game/data/meta.json")
    return dest


def build_items(era_id: str) -> bool:
    """Validate content/items/<era>.yaml against its era (or standalone for common) and compile."""
    import yaml
    src = ROOT / "content" / "items" / f"{era_id}.yaml"
    if not src.exists():
        return True
    doc = yaml.safe_load(src.read_text(encoding="utf-8"))
    era = validator.load_era(SRC / f"{era_id}.yaml") if (SRC / f"{era_id}.yaml").exists() else None
    errs = validator.check_items(doc, era)
    if errs:
        print(f"FAIL items/{src.name}")
        for e in errs:
            print("  -", e)
        return False
    dest = ROOT / "game" / "data" / "items"
    dest.mkdir(parents=True, exist_ok=True)
    (dest / f"{era_id}.json").write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"OK items/{src.name}")
    return True


def build_smart_questions(src: Path = ROOT / "content" / "smart_questions.yaml",
                          dest: Path = ROOT / "game" / "data" / "smart_questions.json") -> Optional[Path]:
    """V20: compile the typed-question bonus facts after validating them against the eras."""
    import yaml
    if not src.exists():
        return dest
    doc = yaml.safe_load(src.read_text(encoding="utf-8"))
    eras = {f.stem: validator.load_era(f) for f in sorted(SRC.glob("*.yaml"))}
    errs = validator.check_smart_questions(doc, eras)
    if errs:
        print(f"FAIL {src.name}")
        for e in errs:
            print("  -", e)
        return None
    dest.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("OK smart_questions.yaml -> game/data/smart_questions.json")
    return dest


def main(argv: List[str]) -> int:
    files = [Path(a) for a in argv[1:]] or sorted(SRC.glob("*.yaml"))
    failed = 0
    if len(argv) == 1 and build_meta() is None:
        failed += 1
    for f in files:
        if build_era(f, OUT) is None:
            failed += 1
        elif not build_items(f.stem):
            failed += 1
    if len(argv) == 1 and not build_items("common"):
        failed += 1
    if len(argv) == 1 and build_smart_questions() is None:
        failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
