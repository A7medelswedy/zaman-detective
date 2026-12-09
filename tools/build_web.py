#!/usr/bin/env python
"""Export the web demo (V13.4): light 2D at dist/web2d/, full 3D under dist/web2d/3d/ (?mode=3d).

Usage: python tools/build_web.py [--no-3d]   (upload the whole dist/web2d folder)
"""
import gzip
import os
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "dist" / "web2d"
# "godot" may be a shell shim that CreateProcess cannot start: fall back to the exe itself.
GODOT = os.environ.get("GODOT") or shutil.which("godot.exe") or str(
    pathlib.Path.home() / "bin" / "Godot_v4.7.2-stable_win64.exe")


def export(preset: str, folder: pathlib.Path) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [GODOT, "--headless", "--path", str(ROOT / "game"), "--export-release", preset,
         str(folder / "index.html")],
        check=True, timeout=480, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )


def report(label: str, folder: pathlib.Path) -> None:
    files = [p for p in folder.iterdir() if p.is_file() and p.suffix != ".import"]
    raw = sum(p.stat().st_size for p in files)
    packed = sum(len(gzip.compress(p.read_bytes(), 6)) for p in files)
    print(f"{label}: {raw / 1e6:.1f} MB on disk, {packed / 1e6:.1f} MB gzip")
    for p in files:
        if p.suffix in (".wasm", ".pck"):
            print(f"  {p.name}: {p.stat().st_size / 1e6:.1f} MB")


def main() -> None:
    if "--3d-only" in sys.argv:  # V24: the web game is the 3D game (dist/web3d/, upload that folder)
        out3 = ROOT / "dist" / "web3d"
        export("Web", out3)
        report("3D web", out3)
        return
    export("Web2D", OUT)
    report("2D demo", OUT)
    if "--no-3d" not in sys.argv:
        export("Web", OUT / "3d")
        report("3D (?mode=3d)", OUT / "3d")


if __name__ == "__main__":
    main()
