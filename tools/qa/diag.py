"""Diagnostic: does keyboard input reach the Godot web canvas? Run from repo root."""
import subprocess
import sys
import time
from pathlib import Path

from playwright.sync_api import sync_playwright

OUT = Path("docs/screens/_diag")
OUT.mkdir(parents=True, exist_ok=True)
srv = subprocess.Popen([sys.executable, "-m", "http.server", "8765", "--bind", "127.0.0.1"],
                       cwd="dist/web", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=["--use-gl=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"])
        pg = b.new_page(viewport={"width": 1280, "height": 720})
        pg.on("console", lambda m: print("C:", m.type, m.text[:150]) if m.type != "warning" else None)
        pg.goto("http://127.0.0.1:8765/index.html")
        pg.wait_for_selector("canvas")
        time.sleep(8)
        pg.mouse.click(640, 360)
        time.sleep(1)
        pg.screenshot(path=str(OUT / "a.png"))
        pg.keyboard.press("Escape", delay=300)
        time.sleep(3)
        pg.screenshot(path=str(OUT / "b.png"))
        pg.keyboard.down("n")
        time.sleep(1)
        pg.keyboard.up("n")
        time.sleep(3)
        pg.screenshot(path=str(OUT / "c.png"))
        b.close()
finally:
    srv.terminate()
for x, y in (("a", "b"), ("b", "c")):
    print(x, y, "same" if (OUT / f"{x}.png").read_bytes() == (OUT / f"{y}.png").read_bytes() else "different")
