"""QA: really starts llama-server through the backend's code on a spare port, waits for it, then stops it.

Usage: C:/venvs/zaman/Scripts/python.exe tools/qa/local_autostart_check.py [port]
"""
import os
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app import local_server  # noqa: E402

url = f"http://127.0.0.1:{sys.argv[1] if len(sys.argv) > 1 else 8082}/v1"
os.environ["LOCAL_LLM_URL"] = url
started = []
real_popen = subprocess.Popen


def popen(*a, **k):
    started.append(real_popen(*a, **k))
    return started[-1]


local_server.subprocess.Popen = popen
t = time.perf_counter()
state = local_server.ensure()
print("first call:", state)
try:
    while state == "starting" and time.perf_counter() - t < 120:
        time.sleep(2)
        state = "alive" if local_server.is_alive(url) else "starting"
    print("result:", state, f"after {time.perf_counter() - t:.0f} s; processes started: {len(started)}")
finally:
    for p in started:
        p.terminate()
