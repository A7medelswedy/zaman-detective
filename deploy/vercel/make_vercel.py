"""Assemble the AI service for Vercel (Hobby, free) into dist/vercel: same minimal files as deploy/hf_space, no keys.

The service is stateless per request (game state lives in the client); its in-memory reply cache, key parking and
breakers are per instance, and every disk write (logs, TTS cache, play data) is best-effort and skipped on Vercel's
read-only filesystem.
  python deploy/vercel/make_vercel.py   then, in dist/vercel:  npx vercel  /  npx vercel --prod
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "dist" / "vercel"
PARTS = ["backend/app", "game/data/eras", "game/data/offline", "content/voices.yaml"]

keep = OUT / ".vercel"  # the project link made by `vercel` survives a rebuild
saved = None
if keep.exists():
    saved = ROOT / "dist" / "_vercel_link"
    shutil.rmtree(saved, ignore_errors=True)
    shutil.move(str(keep), str(saved))
shutil.rmtree(OUT, ignore_errors=True)
OUT.mkdir(parents=True)
if saved:
    shutil.move(str(saved), str(keep))
for f in ("index.py", "vercel.json", ".vercelignore"):
    shutil.copy(Path(__file__).parent / f, OUT / f)
shutil.copy(ROOT / "backend/requirements.txt", OUT / "requirements.txt")
skip = shutil.ignore_patterns("__pycache__", "*.pyc", ".env*", "*.jsonl")
for p in PARTS:
    src, dst = ROOT / p, OUT / p
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(src, dst, ignore=skip) if src.is_dir() else shutil.copy(src, dst)
print(f"wrote {OUT} ({sum(1 for x in OUT.rglob('*') if x.is_file())} files)")
