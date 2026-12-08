"""QA: which providers does the backend chain hold with the current backend/.env? Prints names only, never keys."""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app import main  # noqa: E402,F401  (loads backend/.env the way the server does)
from app.providers import build_chain  # noqa: E402

os.environ.setdefault("LOCAL_LLM_URL", "http://127.0.0.1:8081/v1")
print("PRIMARY_PROVIDER:", os.environ.get("PRIMARY_PROVIDER", "(unset)"), "| FALLBACK_PROVIDER:", os.environ.get("FALLBACK_PROVIDER", "(unset)"))
print("gemini key set:", bool(os.environ.get("GEMINI_API_KEY")), "| chain:", [p.name for p in build_chain()])
