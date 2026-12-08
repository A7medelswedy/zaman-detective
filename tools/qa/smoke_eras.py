"""Headless smoke: main scene, then each era one at a time (3D default and 2D fallback). Fails on script errors.

Usage: python tools/qa/smoke_eras.py
"""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BAD = re.compile(r"SCRIPT ERROR|Parse Error|^ERROR")


def run(label, scene, env_extra):
    godot = shutil.which("godot") or r"C:\Users\amras\bin\Godot_v4.7.2-stable_win64.exe"
    cmd = [godot, "--headless", "--path", str(ROOT / "game")] + ([scene] if scene else []) + ["--quit-after", "300"]
    try:
        p = subprocess.run(cmd, env={**os.environ, "ZAMAN_NO_TOUR": "1", **env_extra}, capture_output=True,
                           text=True, encoding="utf-8", errors="replace", timeout=240)
    except subprocess.TimeoutExpired:
        print(f"{label}: TIMEOUT")
        return False
    lines = (p.stdout + p.stderr).splitlines()
    bad = [l for l in lines if BAD.search(l)]
    print(f"{label}: exit={p.returncode} script_errors={sum('SCRIPT ERROR' in l for l in lines)} error_lines={len(bad)}")
    for l in bad[:5]:
        print("    " + l[:200])
    return p.returncode == 0 and not any("SCRIPT ERROR" in l or "Parse Error" in l for l in lines)


def main():
    results = [run("main", None, {})]
    for era in ("prehistoric", "pharaonic", "fatimid"):
        for mode, extra in (("3d", {}), ("2d", {"ZAMAN_2D": "1"})):
            results.append(run(f"{era} {mode}", f"res://scenes/eras/{era}.tscn", {"ZAMAN_DEBUG_ERA": era, **extra}))
    print("PASS" if all(results) else "FAIL")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
