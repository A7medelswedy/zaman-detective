"""V17.1 licence check: every tracked file under game/assets must be disclosed.

A file counts as disclosed when one of these is true:
  1. its file name (or its name without extension) appears in docs/ASSETS.md, docs/CREDITS.md or
     game/assets/3d/CREDITS.md;
  2. a folder that contains it is named there by path (at least two levels deep, e.g. assets/audio/sfx/),
     so "assets/" alone does not disclose everything;
  3. its folder (or a parent folder below game/assets/<kind>/) holds a licence file (license.txt, LICENSE*,
     CREDITS*, README*) that came with the asset.
Engine side files (.import, .uid) and the licence files themselves are skipped.

Usage: python tools/qa/licence_check.py [--list]   exit 0 = every file disclosed, 1 = gaps (printed).
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOCS = [ROOT / "docs/ASSETS.md", ROOT / "docs/CREDITS.md", ROOT / "game/assets/3d/CREDITS.md"]
SKIP_EXT = {".import", ".uid"}
LICENCE_NAME = re.compile(r"^(license|licence|credits|readme|ofl)[^/]*$", re.I)


def tracked_assets():
    out = subprocess.run(["git", "ls-files", "game/assets"], cwd=ROOT, capture_output=True, text=True,
                         encoding="utf-8", check=True).stdout
    return [l for l in out.splitlines() if l and Path(l).suffix.lower() not in SKIP_EXT]


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    text = "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in DOCS if p.exists())
    norm = text.replace("\\", "/")
    files = tracked_assets()
    licence_dirs = {str(Path(f).parent).replace("\\", "/") for f in files if LICENCE_NAME.match(Path(f).name)}
    gaps = []
    for f in files:
        p = Path(f)
        if LICENCE_NAME.match(p.name):
            continue
        if p.name in norm or (len(p.stem) >= 4 and p.stem in norm):
            continue
        parts = p.parts  # game, assets, a, b, ..., name
        dirs = ["/".join(parts[1:i]) for i in range(len(parts) - 1, 2, -1)]  # assets/a/b .. assets/a
        if any(d + "/" in norm or d + "`" in norm or d + " " in norm for d in dirs):
            continue
        full_dirs = ["/".join(parts[:i]) for i in range(len(parts) - 1, 3, -1)]  # below game/assets/<kind>
        if any(d in licence_dirs for d in full_dirs):
            continue
        gaps.append(f)
    print(f"licence: {len(files)} asset files, {len(gaps)} without a row in ASSETS/CREDITS")
    if "--by-dir" in sys.argv:
        counts = {}
        for g in gaps:
            d = str(Path(g).parent).replace("\\", "/")
            counts[d] = counts.get(d, 0) + 1
        for d, n in sorted(counts.items(), key=lambda kv: -kv[1]):
            print(f"  {n:4d} {d}")
        return 1 if gaps else 0
    shown = gaps if "--list" in sys.argv else gaps[:15]
    for g in shown:
        print("  MISSING:", g)
    if len(gaps) > len(shown):
        print(f"  ... {len(gaps) - len(shown)} more (use --list)")
    return 1 if gaps else 0


if __name__ == "__main__":
    sys.exit(main())
