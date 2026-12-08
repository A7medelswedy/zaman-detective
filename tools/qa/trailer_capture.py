"""Records raw footage for the 3-minute trailer (docs/AWARDS_AND_PITCH.md) from dist/web.

Usage: python tools/qa/trailer_capture.py [--headed]
Output: docs/trailer/raw/*.webm (1280x720) + docs/trailer/shots/*.png.
Stitch + voice-over by hand. Headless software GL is slow (5-29 fps), so for the
final trailer run with --headed on a GPU machine.
"""
import socket
import subprocess
import sys
import time
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / "dist" / "web"
RAW = ROOT / "docs" / "trailer" / "raw"
SHOTS = ROOT / "docs" / "trailer" / "shots"


def free_port() -> int:
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def main() -> int:
    headed = "--headed" in sys.argv
    RAW.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    port = free_port()
    srv = subprocess.Popen([sys.executable, "-m", "http.server", str(port), "--bind", "127.0.0.1"],
                           cwd=str(WEB), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(1.5)
        with sync_playwright() as p:
            b = p.chromium.launch(headless=not headed,
                                  args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
            ctx = b.new_context(viewport={"width": 1280, "height": 720},
                                record_video_dir=str(RAW), record_video_size={"width": 1280, "height": 720})
            page = ctx.new_page()
            page.goto(f"http://127.0.0.1:{port}/index.html", timeout=60000)
            page.wait_for_selector("canvas", timeout=60000)
            time.sleep(6)

            def hold(key: str, secs: float) -> None:
                page.keyboard.down(key)
                time.sleep(secs)
                page.keyboard.up(key)

            def tap(key: str, wait: float) -> None:
                page.keyboard.down(key)
                time.sleep(0.8)
                page.keyboard.up(key)
                time.sleep(wait)

            page.screenshot(path=str(SHOTS / "t01_title.png"))
            time.sleep(4)
            page.mouse.click(640, 296)  # new game
            time.sleep(3)
            page.mouse.click(1165, 55)  # skip intro
            time.sleep(3)
            page.mouse.click(640, 360)
            time.sleep(2)
            page.screenshot(path=str(SHOTS / "t02_era.png"))
            hold("a", 1.6)
            hold("w", 1.2)
            page.screenshot(path=str(SHOTS / "t03_near_npc.png"))
            tap("e", 4)
            page.screenshot(path=str(SHOTS / "t04_dialogue.png"))
            tap("n", 3)
            page.screenshot(path=str(SHOTS / "t05_notebook.png"))
            tap("n", 1)
            tap("Escape", 3)
            page.screenshot(path=str(SHOTS / "t06_settings_offline.png"))
            ctx.close()  # flushes the video
            b.close()
    finally:
        srv.terminate()
    print("clips:", [f.name for f in RAW.glob("*.webm")], "shots:", len(list(SHOTS.glob("*.png"))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
