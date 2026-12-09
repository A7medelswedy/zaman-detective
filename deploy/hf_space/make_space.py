"""Assemble the files a Hugging Face Space needs into dist/hf_space (no keys, no logs, no cache).

  python deploy/hf_space/make_space.py      then upload dist/hf_space to the Space (git push or web upload)
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "dist" / "hf_space"
PARTS = ["backend/app", "backend/requirements.txt", "game/data/eras", "game/data/offline", "content/voices.yaml"]

shutil.rmtree(OUT, ignore_errors=True)
OUT.mkdir(parents=True)
for f in ("Dockerfile", "README.md"):
    shutil.copy(Path(__file__).parent / f, OUT / f)
skip = shutil.ignore_patterns("__pycache__", "*.pyc", ".env*", "*.jsonl")
for p in PARTS:
    src, dst = ROOT / p, OUT / p
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(src, dst, ignore=skip) if src.is_dir() else shutil.copy(src, dst)
n = sum(1 for x in OUT.rglob("*") if x.is_file())
print(f"wrote {OUT} ({n} files)")
