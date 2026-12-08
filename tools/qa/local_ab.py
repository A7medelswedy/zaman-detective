"""Runs the V15.1 variants one after another on the same probes (local model only + the offline TalkService).

Usage: python tools/qa/local_ab.py      writes backend/eval/local_<variant>.json[l]
"""
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
VARIANTS = {
    "old": {"LOCAL_TUNED": "0"},
    "full": {"LOCAL_TUNED": "1", "LOCAL_PROMPT": "full"},
    "compact": {"LOCAL_TUNED": "1", "LOCAL_PROMPT": "compact"},
}

for tag in sys.argv[1:] or VARIANTS:
    print("== variant", tag, flush=True)
    subprocess.run([sys.executable, str(HERE / "local_eval.py"), tag, "--layers", "local", "hybrid"],
                   env={**os.environ, **VARIANTS[tag]}, timeout=3600)
