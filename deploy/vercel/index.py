"""Vercel entrypoint (zero-config FastAPI: Vercel looks for `app` in index.py). The service code lives in backend/app."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "backend"))

from app.main import app  # noqa: E402,F401
