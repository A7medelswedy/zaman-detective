"""Run THIS checkout's backend on a spare port for a QA run, so another running backend is not touched.
Usage: python tools/qa/run_backend.py [port]   (reads backend/.env itself; never prints it)"""
import os
import sys
from pathlib import Path

import uvicorn

backend = Path(__file__).resolve().parents[2] / "backend"
os.environ.setdefault("LOCAL_LLM_URL", "http://127.0.0.1:8081/v1")
sys.path.insert(0, str(backend))
env_file = backend / ".env"
uvicorn.run("app.main:app", port=int(sys.argv[1]) if len(sys.argv) > 1 else 8010,
            env_file=str(env_file) if env_file.exists() else None, log_level="warning")
