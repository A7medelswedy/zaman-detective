"""Voice-over generator (Gemini TTS) for the Archivist, inner voice, history notes and verdict lines.

Collects Arabic lines from content/meta/meta.yaml (text_ar, inner_voice, history_ar) and the eras'
history_note, then writes game/assets/audio/voice/voice_<sha1(text)[:10]>.wav (24 kHz 16-bit mono PCM).
The game finds a clip by hashing the exact line (Sound.voice_id), so nothing else needs wiring.

Key: GEMINI_API_KEY from env or backend/.env (never printed). Existing clips are skipped.
Model: env GEMINI_TTS_MODEL (default gemini-2.5-flash-preview-tts); voice: env GEMINI_TTS_VOICE
(default Kore). Confirm both against ai.google.dev/gemini-api/docs/speech-generation on first run.
Usage: python tools/gen_voice.py [--list] [--limit N]
"""
import argparse
import base64
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/audio/voice"
MODEL = os.environ.get("GEMINI_TTS_MODEL", "gemini-3.8-flash-tts")
VOICE = os.environ.get("GEMINI_TTS_VOICE", "Kore")
STYLE = "Say in clear Egyptian Arabic, warm and measured, like a storyteller: "


def voice_id(text: str) -> str:
    """Must match Sound.voice_id() in game/scripts/core/sound.gd."""
    return "voice_" + hashlib.sha1(text.strip().encode("utf-8")).hexdigest()[:10]


def collect_lines() -> list[str]:
    meta = yaml.safe_load((ROOT / "content/meta/meta.yaml").read_text(encoding="utf-8"))
    # inner_voice / history_ar may be dicts of strings or lists of strings
    def strings(node):
        if isinstance(node, str):
            yield node
        elif isinstance(node, dict):
            for v in node.values():
                yield from strings(v)
        elif isinstance(node, list):
            for v in node:
                yield from strings(v)

    def find(node, keys):
        if isinstance(node, dict):
            for k, v in node.items():
                if k in keys:
                    yield from strings(v)
                else:
                    yield from find(v, keys)
        elif isinstance(node, list):
            for v in node:
                yield from find(v, keys)

    lines = list(find(meta, {"text_ar", "inner_voice", "history_ar"}))
    for f in sorted((ROOT / "content/eras").glob("*.yaml")):
        era = yaml.safe_load(f.read_text(encoding="utf-8"))
        if isinstance(era, dict) and era.get("history_note"):
            lines.append(" ".join(str(era["history_note"]).split()))
    seen, uniq = set(), []
    for t in lines:
        t = t.strip()
        if t and t not in seen:
            seen.add(t)
            uniq.append(t)
    return uniq


def load_key() -> str:
    key = os.environ.get("GEMINI_API_KEY", "")
    env = ROOT / "backend/.env"
    if not key and env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if line.startswith("GEMINI_API_KEY="):
                key = line.split("=", 1)[1].strip().strip('"')
    return key


def synth(text: str, key: str, retries: int = 3) -> bytes:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
    body = {
        "contents": [{"parts": [{"text": STYLE + text}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": VOICE}}},
        },
    }
    req = urllib.request.Request(
        url, json.dumps(body).encode(), {"Content-Type": "application/json", "x-goog-api-key": key}
    )
    for i in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                data = json.load(r)
            b64 = data["candidates"][0]["content"]["parts"][0]["inlineData"]["data"]
            return base64.b64decode(b64)
        except urllib.error.HTTPError as e:
            if e.code == 429 and i < retries - 1:
                time.sleep(20 * (i + 1))
                continue
            raise
    raise RuntimeError("unreachable")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true", help="print ids + lines only")
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    lines = collect_lines()
    if a.list:
        for t in lines:
            print(voice_id(t), len(t))
        print(len(lines), "lines")
        return 0
    key = load_key()
    if not key:
        print("GEMINI_API_KEY missing (backend/.env); nothing generated.")
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    done = 0
    for t in lines:
        path = OUT / (voice_id(t) + ".wav")
        if path.exists():
            continue
        pcm = synth(t, key)
        with wave.open(str(path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(24000)
            w.writeframes(pcm)
        done += 1
        print("wrote", path.name)
        if a.limit and done >= a.limit:
            break
        time.sleep(2)
    print(done, "clips generated")
    return 0


if __name__ == "__main__":
    sys.exit(main())
