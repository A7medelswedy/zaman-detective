"""Starts llama-server on a spare port, runs eval/compare_providers against it, always stops it.

Usage: python tools/qa/local_eval.py <tag> [--n 1] [--layers local pipeline] [--model path.gguf]
Writes backend/eval/local_<tag>.json (summary) and backend/eval/local_<tag>.jsonl (every local reply).
"""
import argparse
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))

from app import local_server  # noqa: E402

PORT = 8097


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("tag")
    ap.add_argument("--n", type=int, default=1)
    ap.add_argument("--layers", nargs="+", default=["local"])
    ap.add_argument("--model", default=str(local_server.MODEL_FILE))
    ap.add_argument("--pace", type=float, default=4.0)
    a = ap.parse_args()
    url = f"http://127.0.0.1:{PORT}/v1"
    binary = local_server.find_binary()  # LOCAL_GPU=0 keeps the CPU build (the V15-V19 numbers were CPU)
    dev = local_server.gpu_device(binary)
    gpu = ["--device", dev, "-ngl", "99"] if dev else []
    print("llama-server:", binary.parent.name, dev or "cpu", flush=True)
    server = subprocess.Popen(
        [str(binary), "-m", a.model, "-c", "4096", "--host", "127.0.0.1", "--port", str(PORT), *gpu],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        for _ in range(60):
            if local_server.is_alive(url):
                break
            time.sleep(2)
        else:
            sys.exit("llama-server did not start")
        out = ROOT / "backend" / "eval" / f"local_{a.tag}"
        cmd = [sys.executable, "-m", "eval.compare_providers", "--layers", *a.layers, "--n", str(a.n),
               "--pace", str(a.pace), "--no-judge", "--out", f"{out}.json", "--dump", f"{out}.jsonl"]
        subprocess.run(cmd, cwd=ROOT / "backend", env={**os.environ, "LOCAL_LLM_URL": url}, timeout=3600)
    finally:
        server.kill()


if __name__ == "__main__":
    main()
