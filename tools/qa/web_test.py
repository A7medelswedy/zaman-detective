#!/usr/bin/env python
"""V13.4: load the web demo in headless Chromium, time it, play a few steps, take screenshots.

Usage: python tools/qa/web_test.py [query:?x=y] [step ...]
Steps: wait:S  click:X,Y  key:K[,S]  type:TEXT  shot:NAME
Serves dist/web2d on a free local port (build it first: python tools/build_web.py).
"""
import functools
import http.server
import pathlib
import sys
import threading
import time

from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHOTS = ROOT / "docs/screens/v13/web"


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def main() -> None:
    steps = sys.argv[1:] or ["wait:4", "shot:title"]
    query = ""
    if steps[0].startswith("query:"):
        query = steps.pop(0)[6:]
    server = http.server.ThreadingHTTPServer(
        ("127.0.0.1", 0), functools.partial(Quiet, directory=str(ROOT / "dist/web2d")))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    SHOTS.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader",
                                          "--ignore-gpu-blocklist"])
        page = browser.new_page(viewport={"width": 1280, "height": 720})
        errors, calls = [], []
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on("request", lambda r: calls.append(r.url) if "/health" in r.url or "/npc/" in r.url else None)
        start = time.time()
        page.goto(f"http://127.0.0.1:{server.server_port}/index.html{query}")
        page.wait_for_function("!document.getElementById('status')", timeout=90000)
        print(f"engine started after {time.time() - start:.1f} s, url {page.url}")
        for step in steps:
            kind, _, arg = step.partition(":")
            if kind == "wait":
                page.wait_for_timeout(float(arg) * 1000)
            elif kind == "click":
                x, y = map(int, arg.split(","))
                page.mouse.move(x, y)
                page.mouse.down()
                page.wait_for_timeout(120)
                page.mouse.up()
            elif kind == "key":
                key, _, secs = arg.partition(",")
                page.keyboard.down(key)
                page.wait_for_timeout(float(secs or 0.12) * 1000)
                page.keyboard.up(key)
            elif kind == "type":
                page.keyboard.type(arg, delay=60)
            elif kind == "shot":
                page.screenshot(path=str(SHOTS / f"{arg}.png"))
        print("backend calls:", len(calls), calls[:2])
        print("console errors:", len(errors))
        for line in errors[:6]:
            print("  ", line[:200])
        browser.close()
    server.shutdown()


if __name__ == "__main__":
    main()
