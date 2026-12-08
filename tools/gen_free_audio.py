"""V17.2 audio pipeline: STT check, one licence row per audio file, and the old edge-tts generator.

V18.1: the shipped clips are Gemini TTS (tools/gen_gemini_voice.py). `voice` (edge-tts) is a disabled last
resort that only runs with ENABLE_EDGE_TTS=1.

Config: tools/audio/free_audio.yaml. Manifest (written, reproducible): tools/audio/free_audio_manifest.json.

  python tools/gen_free_audio.py voice [--dry] [--limit N]   generate MISSING clips only (never overwrites)
  python tools/gen_free_audio.py stt [--model small]          faster-whisper transcript check -> docs/VOICE_STT.md
  python tools/gen_free_audio.py status                       audio sources table -> docs/AUDIO_SOURCES.md

Voices: edge-tts is an unofficial client of Microsoft Edge's online "Read aloud" voices (ar-EG-SalmaNeural,
ar-EG-ShakirNeural). It is used only at build time; the game ships the clips and never calls it (offline path).
Every clip is decoded, loudness-normalised to the voice target (-16 LUFS, peak <= -1 dBFS) and written as
Ogg Vorbis, so it plays at the same level as the existing clips without a per-clip gain entry.
Existing clips are never touched (the human's rule: the old greetings and the intro narrator stay).
"""
from __future__ import annotations

import argparse
import asyncio
import difflib
import hashlib
import json
import os
import re
import sys
import tempfile
import time
import wave
from pathlib import Path

import numpy as np
import yaml

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "audio"))
import loudness  # noqa: E402  (BS.1770 measure, same code as the V12.7 audit)

CFG_PATH = ROOT / "tools/audio/free_audio.yaml"
MANIFEST = ROOT / "tools/audio/free_audio_manifest.json"
VOICE_DIR = ROOT / "game/assets/audio/voice"
NPC_DIR = VOICE_DIR / "npc"
AUDIO_DIR = ROOT / "game/assets/audio"
EXTS = ("ogg", "wav", "mp3")
CLOCK_GD = ROOT / "game/scripts/ui/clock_room_intro.gd"
SPEAKER_PREFIX = re.compile(r"^[^:\n]{2,20}:\s+")


def voice_id(text: str) -> str:
    """Must match Sound.voice_id() in game/scripts/core/sound.gd."""
    return "voice_" + hashlib.sha1(text.strip().encode("utf-8")).hexdigest()[:10]


def spoken(text: str) -> str:
    """The words to say: drop a leading 'speaker: ' label (Sound also looks the clip up without it)."""
    return SPEAKER_PREFIX.sub("", text.strip(), count=1)


def cfg() -> dict:
    return yaml.safe_load(CFG_PATH.read_text(encoding="utf-8"))


# ---------------------------------------------------------------- line collection
def collect_hashed() -> list[dict]:
    """Every line the game plays through Sound.play_voice, with the profile that should speak it."""
    out: list[dict] = []
    meta = yaml.safe_load((ROOT / "content/meta/meta.yaml").read_text(encoding="utf-8"))

    def strings(node):
        if isinstance(node, str):
            yield node
        elif isinstance(node, dict):
            for v in node.values():
                yield from strings(v)
        elif isinstance(node, list):
            for v in node:
                yield from strings(v)

    def walk(node, profile: str):
        if isinstance(node, dict):
            prof = str(node.get("speaker", profile))
            for k, v in node.items():
                if k == "text_ar":
                    for s in strings(v):
                        out.append({"text": s, "profile": prof, "src": "meta.yaml"})
                elif k == "inner_voice":
                    for s in strings(v):
                        out.append({"text": s, "profile": "inner_voice", "src": "meta.yaml"})
                elif k == "history_ar":
                    for s in strings(v):
                        out.append({"text": s, "profile": "narrator", "src": "meta.yaml"})
                else:
                    walk(v, prof)
        elif isinstance(node, list):
            for v in node:
                walk(v, profile)

    walk(meta, "archivist")
    for f in sorted((ROOT / "content/eras").glob("*.yaml")):
        era = yaml.safe_load(f.read_text(encoding="utf-8"))
        if isinstance(era, dict) and era.get("history_note"):
            out.append({"text": " ".join(str(era["history_note"]).split()), "profile": "narrator",
                        "src": f.name})
    # Clock Room intro: const LINES in the GDScript (text shown with an "أمين الأرشيف: " label).
    gd = CLOCK_GD.read_text(encoding="utf-8")
    block = gd.split("const LINES", 1)[1].split("= [", 1)[1].split("\n]", 1)[0]
    for s in re.findall(r'"([^"]+)"', block):
        out.append({"text": spoken(s), "profile": "archivist", "src": "clock_room_intro.gd"})
    seen, uniq = set(), []
    for r in out:
        r["text"] = r["text"].strip()
        if r["profile"] not in cfg()["profiles"]:
            r["profile"] = "archivist"
        if r["text"] and r["text"] not in seen:
            seen.add(r["text"])
            r["id"] = voice_id(r["text"])
            r["path"] = f"voice/{r['id']}.ogg"
            uniq.append(r)
    return uniq


def collect_all() -> list[dict]:
    rows = collect_hashed()
    for n in cfg()["npc_lines"]:
        rows.append({"text": n["text"].strip(), "profile": n["npc"], "src": "free_audio.yaml",
                     "id": f"{n['npc']}_{n['kind']}", "path": f"voice/npc/{n['npc']}_{n['kind']}.ogg"})
    return rows


def existing(row: dict) -> Path | None:
    base = AUDIO_DIR / row["path"]
    for e in EXTS:
        p = base.with_suffix("." + e)
        if p.exists():
            return p
    return None


# ---------------------------------------------------------------- synthesis
async def _edge(text: str, prof: dict, out_mp3: Path) -> None:
    import edge_tts
    com = edge_tts.Communicate(text, prof["voice"], rate=prof.get("rate", "+0%"),
                               pitch=prof.get("pitch", "+0Hz"), volume=prof.get("volume", "+0%"))
    await asyncio.wait_for(com.save(str(out_mp3)), timeout=60)


def _lufs(x: np.ndarray, rate: int) -> dict:
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "m.wav"
        _write_wav(p, x, rate)
        return loudness.measure(p)


def _write_wav(p: Path, x: np.ndarray, rate: int) -> None:
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(str(p), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())


def normalise(mp3: Path, out_ogg: Path, target: float, ceil: float) -> dict:
    import soundfile as sf
    x, rate = sf.read(str(mp3), dtype="float64", always_2d=True)
    x = x.mean(axis=1)
    # trim edge silence (edge-tts pads ~100-300 ms), keep 80 ms of air
    env = np.abs(x) > 10 ** (-50 / 20)
    if env.any():
        a, b = np.argmax(env), len(env) - np.argmax(env[::-1])
        pad = int(0.08 * rate)
        x = x[max(0, a - pad): min(len(x), b + pad)]
    m = _lufs(x, rate)
    peak_db = 20 * np.log10(max(float(np.max(np.abs(x))), 1e-9))
    gain = 0.0 if m["lufs"] is None else min(target - m["lufs"], 9.0)
    y = x * 10 ** (gain / 20)
    c = 10 ** (ceil / 20)
    if np.max(np.abs(y)) > c:  # a few speech peaks: soft-limit them instead of turning the whole clip down
        t = 0.5 * c
        over = np.abs(y) > t
        y[over] = np.sign(y[over]) * (t + (c - t) * np.tanh((np.abs(y[over]) - t) / (c - t)))
    # libsndfile's Vorbis encoder crashes (native, no traceback) on one big write of a long clip: write in blocks
    with sf.SoundFile(str(out_ogg), "w", rate, 1, format="OGG", subtype="VORBIS") as fh:
        for i in range(0, len(y), 4096):
            fh.write(y[i:i + 4096])
    after = _lufs(y, rate)
    return {"secs": round(len(y) / rate, 2), "lufs_raw": m["lufs"], "gain_db": round(gain, 1),
            "lufs": after["lufs"], "peak_db": after["peak_db"]}


def cmd_voice(a) -> int:
    if not a.dry and os.environ.get("ENABLE_EDGE_TTS") != "1":
        print("edge-tts is disabled: use tools/gen_gemini_voice.py (ENABLE_EDGE_TTS=1 = last resort)")
        return 1
    c = cfg()
    rows = collect_all()
    man = _load_manifest()
    todo = [r for r in rows if existing(r) is None]
    print(f"{len(rows)} voiced lines, {len(rows) - len(todo)} already have a clip, {len(todo)} missing")
    if a.dry:
        for r in todo:
            print(" ", r["path"], r["profile"], r["text"][:50])
        return 0
    import edge_tts
    done = 0
    for r in todo:
        prof = c["profiles"][r["profile"]]
        out = AUDIO_DIR / r["path"]
        out.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory() as d:
            mp3 = Path(d) / "a.mp3"
            for attempt in range(3):
                try:
                    asyncio.run(_edge(r["text"], prof, mp3))
                    break
                except Exception as e:  # network hiccup: retry, then skip this line (never break the run)
                    print("  retry", r["id"], type(e).__name__)
                    time.sleep(3 * (attempt + 1))
            if not mp3.exists() or mp3.stat().st_size < 1000:
                print("  FAILED", r["id"])
                continue
            info = normalise(mp3, out, c["loudness_target_lufs"], c["peak_ceiling_dbfs"])
        man[r["path"]] = {"text": r["text"], "profile": r["profile"], **prof, "engine": "edge-tts "
                          + getattr(edge_tts, "__version__", "?"), "source": r["src"],
                          "generated": time.strftime("%Y-%m-%d"), "licence": "generated by the team with "
                          "edge-tts (unofficial Microsoft Edge read-aloud voices)", **info}
        _save_manifest(man)
        done += 1
        print("wrote", r["path"], info["secs"], "s", info["lufs"], "LUFS")
        if a.limit and done >= a.limit:
            break
    print(done, "clips generated")
    return 0


# ---------------------------------------------------------------- STT check
AR_DIAC = re.compile(r"[ؗ-ًؚ-ْٰـ]")


def norm_ar(s: str) -> str:
    s = AR_DIAC.sub("", s)
    s = re.sub("[إأآا]", "ا", s)
    s = s.replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و").replace("ئ", "ي")
    s = re.sub(r"[^ء-ي0-9 ]", " ", s)
    return " ".join(s.split())


def _pcm16k(f: Path) -> np.ndarray:
    """Decode with libsndfile and resample to 16 kHz mono (avoids PyAV version issues)."""
    import soundfile as sf
    x, rate = sf.read(str(f), dtype="float32", always_2d=True)
    x = x.mean(axis=1)
    n = int(len(x) * 16000 / rate)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x).astype(np.float32)


def cmd_stt(a) -> int:
    from faster_whisper import WhisperModel
    man = _load_manifest()
    if not man:
        print("manifest empty: run `voice` first")
        return 1
    model = WhisperModel(a.model, device="cpu", compute_type="int8")
    rows, fails = [], 0
    for path, m in sorted(man.items()):
        f = AUDIO_DIR / path
        if not f.exists():
            continue
        segs, _ = model.transcribe(_pcm16k(f), language="ar", beam_size=1, vad_filter=False)
        hyp = " ".join(s.text for s in segs).strip()
        ref_n, hyp_n = norm_ar(m["text"]), norm_ar(hyp)
        score = difflib.SequenceMatcher(None, ref_n, hyp_n).ratio()
        # TTS speaking extra words (a leaked style prompt) shows up as a long transcript
        extra = len(hyp_n) > 1.4 * len(ref_n) + 10
        ok = score >= a.min_score and not extra
        fails += 0 if ok else 1
        m.update(stt_text=hyp, stt_score=round(score, 2), stt_ok=ok, stt_model=f"faster-whisper {a.model}")
        rows.append((path, m))
        print(("ok  " if ok else "FAIL"), f"{score:.2f}", path)
    _save_manifest(man)
    lines = ["# Voice clip speech-to-text check (V17.2, V18.1)", "",
             f"`python tools/gen_free_audio.py stt --model {a.model}` transcribes every clip that "
             "the audio manifest lists (faster-whisper, CPU int8, language ar) and compares it "
             "with the intended line after Arabic normalisation (diacritics, alef/ya/ta-marbuta forms, punctuation). "
             f"Pass: similarity >= {a.min_score} and no extra speech (a TTS that reads its own instructions aloud).",
             "", f"Result: {len(rows) - fails}/{len(rows)} pass.", "",
             "| clip | voice | secs | LUFS | score | ok | heard |", "|---|---|---|---|---|---|---|"]
    for path, m in rows:
        lines.append(f"| {path} | {m['profile']} | {m.get('secs')} | {m.get('lufs')} | {m['stt_score']} | "
                     f"{'yes' if m['stt_ok'] else 'NO'} | {m['stt_text'][:70]} |")
    (ROOT / "docs/VOICE_STT.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{len(rows) - fails}/{len(rows)} pass -> docs/VOICE_STT.md")
    return 0 if fails == 0 else 2


# ---------------------------------------------------------------- licence / status table
def _attrib() -> dict:
    out = {}
    f = ROOT / "tools/assets/_raw_audio/ATTRIBUTION.txt"
    if f.exists():
        for line in f.read_text(encoding="utf-8").splitlines():
            parts = [p.strip() for p in line.split("|")]
            if len(parts) >= 5:
                out[parts[0]] = {"what": parts[1], "author": parts[2], "licence": parts[3], "url": parts[4]}
    return out


def audio_rows() -> list[dict]:
    """One row per shipped audio file under game/assets/audio with its source and licence."""
    att, man = _attrib(), _load_manifest()
    gains = json.loads((ROOT / "game/data/audio_levels.json").read_text(encoding="utf-8"))["gain_db"]
    rows = []
    for f in sorted(AUDIO_DIR.rglob("*")):
        if f.suffix.lower()[1:] not in EXTS:
            continue
        rel = f.relative_to(AUDIO_DIR).as_posix()
        r = {"file": rel, "gain_db": gains.get(rel, 0.0)}
        if rel.startswith("raw/") and f.name in att:
            a = att[f.name]
            r.update(source=f"{a['author']}, {a['url']}", licence=a["licence"])
        elif rel in man:
            eng = man[rel]["engine"]
            r.update(source=eng + f" ({man[rel]['voice']})",
                     licence="team-generated (edge-tts, unofficial MS service)" if eng.startswith("edge")
                     else "team-generated (Gemini TTS, Google API terms)")
        elif rel.startswith("voice/"):
            if re.match(r"voice/voice_[^/]*\.wav$", rel):
                src = "Gemini TTS (37 of 44 voice_*.wav) or UNCONFIRMED (the other 7)"
            else:
                src = "UNCONFIRMED: merged speech clip, generating tool not recorded"
            r.update(source=src, licence="team-generated, to be confirmed (NEEDS_HUMAN V10.1)")
        elif re.match(r"(music|amb|sfx)_.*\.wav$", rel):
            r.update(source="tools/gen_audio.py / gen_sfx_feel.py (own synthesis)", licence="CC0 (own work)")
        else:
            r.update(source="UNKNOWN", licence="UNKNOWN")
        rows.append(r)
    return rows


def cmd_status(a) -> int:
    rows = audio_rows()
    lines_all = collect_all()
    missing = [r for r in lines_all if existing(r) is None]
    bad = [r for r in rows if r["licence"] == "UNKNOWN" or not re.search(r"CC0|CC-BY|team|own", r["licence"])]
    out = ["# Audio sources (V17.2)", "",
           "Generated by `python tools/gen_free_audio.py status`: one row per shipped audio file. Licences allowed: "
           "CC0, CC-BY, own work, team-generated. Loudness: `gain` is the per-clip play-time gain from "
           "game/data/audio_levels.json (tools/audio/loudness.py); manifest clips are normalised in the file itself.",
           "", f"Files: {len(rows)}. Unknown or disallowed licence: {len(bad)}. Voiced lines in code/content: "
           f"{len(lines_all)}, without a clip: {len(missing)}. Rows with an UNCONFIRMED generating tool (fully or partly): "
           f"{sum('UNCONFIRMED' in r['source'] for r in rows)}.", "",
           "| file | source | licence | gain dB |", "|---|---|---|---|"]
    for r in rows:
        out.append(f"| {r['file']} | {r['source']} | {r['licence']} | {r['gain_db']} |")
    if missing:
        out += ["", "## Lines still without a clip", ""] + [f"- {r['path']}: {r['text'][:60]}" for r in missing]
    (ROOT / "docs/AUDIO_SOURCES.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"{len(rows)} files, {len(bad)} bad licence rows, {len(missing)} lines without clip -> docs/AUDIO_SOURCES.md")
    return 0 if not bad else 2


def _load_manifest() -> dict:
    return json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}


def _save_manifest(m: dict) -> None:
    MANIFEST.write_text(json.dumps(dict(sorted(m.items())), ensure_ascii=False, indent=1), encoding="utf-8")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("voice")
    v.add_argument("--dry", action="store_true")
    v.add_argument("--limit", type=int, default=0)
    s = sub.add_parser("stt")
    s.add_argument("--model", default="small")
    s.add_argument("--min-score", type=float, default=0.6)
    sub.add_parser("status")
    a = ap.parse_args()
    return {"voice": cmd_voice, "stt": cmd_stt, "status": cmd_status}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
