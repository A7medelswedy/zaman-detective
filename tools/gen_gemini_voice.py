"""V18.1: replace the edge-tts clips with Gemini TTS (same file names, so the game needs no wiring).

    python tools/gen_gemini_voice.py [--dry] [--limit N] [--stt-model small]

Only manifest entries still marked edge-tts are touched, so a run that stops on a quota resumes where it left off.
Every clip: Gemini TTS (all keys, rotated and paced) -> -16 LUFS / peak <= -1 dBFS ogg (same code as
gen_free_audio.py) -> faster-whisper check, one regeneration on failure. A clip that still fails keeps its old file.
It never waits on a daily quota. Keys are read from backend/.env and never printed.
Exit code: 0 all replaced, 2 some remain.
"""
from __future__ import annotations

import argparse
import base64
import difflib
import io
import json
import os
import re
import shutil
import sys
import tempfile
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

import numpy as np

import gen_free_audio as free

ROOT = free.ROOT
SAMPLES = ROOT / "docs/voice_samples"
# Verified with GET /v1beta/models on 2026-12-05. First = newest and the one behind the approved clips; the others
# have their own free-tier quota and take the same prebuilt voice names.
MODELS = ("gemini-3.8-flash-tts", "gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts")
PACE_S = 7.0

# Voice per role. Hashed lines: Kore, the voice of the approved voice_*.wav clips (tools/gen_voice.py).
# Fatimid threats: the greeting clips' tool is not recorded, so the character's voice in content/voice_live.yaml.
VOICES = {"archivist": "Kore", "inner_voice": "Kore", "narrator": "Kore", "forger": "Kore",
          "tariq": "Orus", "umm_hamdan": "Aoede", "ayyub": "Algenib", "hasan": "Fenrir",
          "qadi_ibrahim": "Charon", "nassim": "Iapetus",
          "narrator_v19": "Algieba"}  # V19 opening: its own deep male voice (Kore is not the owner's narrator pick)
STYLES = {
    "archivist": "a warm, wise old keeper of an archive; measured, unhurried, quietly urgent",
    "inner_voice": "a witty young Egyptian university student thinking aloud; lively, playful, amazed",
    "narrator": "a storyteller narrating real history; clear, calm, engaging",
    "forger": "a man confessing in a soft, persuasive, regretful voice",
    "tariq": "a Cairo merchant who is offended and defending himself; indignant but controlled",
    "umm_hamdan": "a dignified older woman, frightened but standing her ground; breathless, firm",
    "ayyub": "a careful scholar answering a threat; low, controlled, tense",
    "hasan": "a rough friendly sailor warning someone to calm down; low, controlled menace",
    "qadi_ibrahim": "a judge giving a warning; low, grave, controlled menace",
    "nassim": "a stern market inspector; low, controlled menace",
    "narrator_v19": "a deep male storyteller opening a mystery; slow, low, suspenseful",
}


def load_keys() -> list[str]:
    env = ROOT / "backend/.env"
    if env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            name, sep, val = line.partition("=")
            if sep and name.strip() in ("GEMINI_API_KEY", "GEMINI_API_KEYS"):
                os.environ.setdefault(name.strip(), val.strip().strip('"').strip("'"))
    sys.path.insert(0, str(ROOT / "backend"))
    from app.providers import gemini_keys_from_env
    return gemini_keys_from_env()


class Quota(RuntimeError):
    pass


class Gemini:
    def __init__(self, keys: list[str]):
        self.keys, self.next, self.last = keys, 0, 0.0
        self.parked: dict[tuple[str, int], float] = {}  # (model, key) -> monotonic time it is usable again

    def synth(self, text: str, voice: str, style: str) -> tuple[bytes, int, str]:
        prompt = (f"Read the transcript aloud in natural Egyptian Arabic. Delivery: {style}. "
                  f"Say only the transcript.\nTranscript:\n{text}")
        body = json.dumps({"contents": [{"parts": [{"text": prompt}]}], "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}}}}).encode()
        for model in MODELS:
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
            for _ in range(len(self.keys)):
                k = self.next
                self.next = (self.next + 1) % len(self.keys)
                if self.parked.get((model, k), 0) > time.monotonic():
                    continue
                time.sleep(max(0.0, self.last + PACE_S - time.monotonic()))
                req = urllib.request.Request(url, body, {"Content-Type": "application/json",
                                                         "x-goog-api-key": self.keys[k]})
                try:
                    self.last = time.monotonic()
                    with urllib.request.urlopen(req, timeout=90) as r:
                        part = json.load(r)["candidates"][0]["content"]["parts"][0]["inlineData"]
                    m = re.search(r"rate=(\d+)", str(part.get("mimeType", "")))
                    return base64.b64decode(part["data"]), int(m.group(1)) if m else 24000, model
                except urllib.error.HTTPError as e:
                    detail = e.read().decode("utf-8", "replace")
                    print(f"  {model} key#{k + 1}: HTTP {e.code}", flush=True)
                    if e.code == 429:
                        wait = 65.0 if "PerMinute" in detail and "PerDay" not in detail else 10 ** 9
                    elif e.code in (401, 403, 404):
                        wait = 10 ** 9
                    else:
                        wait = 20.0
                    self.parked[(model, k)] = time.monotonic() + wait
                except (OSError, KeyError, IndexError, ValueError) as e:
                    print(f"  {model} key#{k + 1}: {type(e).__name__}", flush=True)
        raise Quota("no key/model can produce audio now")


def to_ogg(pcm: bytes, rate: int, out: Path, target: float, ceil: float) -> dict:
    x = np.frombuffer(pcm, dtype="<i2").astype(np.float64) / 32768.0
    x *= 0.89 / max(float(np.abs(x).max()), 1e-6)  # level first: normalise() caps its upward gain at 9 dB
    buf = out.with_suffix(".wav")
    free._write_wav(buf, x, rate)
    return free.normalise(buf, out, target, ceil)


def check(model, f: Path, text: str) -> dict:
    segs, _ = model.transcribe(free._pcm16k(f), language="ar", beam_size=1, vad_filter=False)
    hyp = " ".join(s.text for s in segs).strip()
    ref_n, hyp_n = free.norm_ar(text), free.norm_ar(hyp)
    score = difflib.SequenceMatcher(None, ref_n, hyp_n, autojunk=False).ratio()
    extra = len(hyp_n) > 1.4 * len(ref_n) + 10  # the style direction read aloud
    return {"stt_text": hyp, "stt_score": round(score, 2), "stt_ok": score >= 0.6 and not extra}


def write_samples(man: dict) -> None:
    done = sorted((m["stt_score"], p) for p, m in man.items() if m["engine"].startswith("Gemini"))
    if not done:
        return
    SAMPLES.mkdir(parents=True, exist_ok=True)
    for old in SAMPLES.glob("*.ogg"):
        old.unlink()
    for label, (_, p) in (("best", done[-1]), ("middle", done[len(done) // 2]), ("worst", done[0])):
        shutil.copyfile(free.AUDIO_DIR / p, SAMPLES / f"{label}_{Path(p).name}")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--stt-model", default="small")
    a = ap.parse_args()
    man = free._load_manifest()
    todo = [p for p, m in man.items() if m["engine"].startswith("edge-tts")]
    print(f"{len(todo)} clips still edge-tts")
    if a.dry or not todo:
        for p in todo:
            print(" ", p, man[p]["profile"], VOICES[man[p]["profile"]])
        write_samples(man)
        return 2 if todo else 0
    keys = load_keys()
    if not keys:
        print("no Gemini key in backend/.env")
        return 2
    from faster_whisper import WhisperModel
    stt = WhisperModel(a.stt_model, device="cpu", compute_type="int8")
    cfg = free.cfg()
    api, done = Gemini(keys), 0
    for path in todo[: a.limit or None]:
        row = man[path]
        prof = row["profile"]
        best = None
        try:
            with tempfile.TemporaryDirectory() as d:
                for attempt in range(2):
                    pcm, rate, model = api.synth(row["text"], VOICES[prof], STYLES[prof])
                    out = Path(d) / f"{attempt}.ogg"
                    info = to_ogg(pcm, rate, out, cfg["loudness_target_lufs"], cfg["peak_ceiling_dbfs"])
                    res = check(stt, out, row["text"])
                    if best is None or (res["stt_ok"], res["stt_score"]) > (best[2]["stt_ok"], best[2]["stt_score"]):
                        best = (out.read_bytes(), info, res, model)
                    if best[2]["stt_ok"]:
                        break
        except Quota as e:
            print("STOP:", e)
            if best is None or not best[2]["stt_ok"]:
                break
        data, info, res, model = best
        if not res["stt_ok"]:
            print("STT FAIL, old clip kept:", path, res["stt_score"])
            continue
        (free.AUDIO_DIR / path).write_bytes(data)
        man[path] = {"text": row["text"], "profile": prof, "voice": VOICES[prof], "style": STYLES[prof],
                     "engine": f"Gemini TTS {model}", "source": row["source"],
                     "generated": time.strftime("%Y-%m-%d"),
                     "licence": "generated by the team with Gemini TTS (Google API terms)", **info, **res,
                     "stt_model": f"faster-whisper {a.stt_model}"}
        free._save_manifest(man)
        done += 1
        print(f"wrote {path} {VOICES[prof]} {model} {info['secs']}s {info['lufs']} LUFS stt {res['stt_score']}",
              flush=True)
    write_samples(man)
    left = sum(m["engine"].startswith("edge-tts") for m in man.values())
    print(f"{done} replaced, {left} still edge-tts")
    return 2 if left else 0


if __name__ == "__main__":
    sys.exit(main())
