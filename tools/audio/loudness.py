"""V12.7 loudness audit (ITU-R BS.1770-4 integrated loudness, numpy only, no ffmpeg).

Input: the WAVs written by tools/audio/decode_audio.gd (Godot decodes ogg/wav/mp3 exactly as the game does).
Output: docs/AUDIO_LOUDNESS.md (table) and game/data/audio_levels.json (per-clip gain in dB that brings each
clip to its category target; the game applies it at play time, the files are not rewritten).

Run:
  godot --headless --path game -s C:/Projects/zaman-v2/tools/audio/decode_audio.gd -- C:/Projects/zaman-v2/tools/audio/_decoded
  python tools/audio/loudness.py tools/audio/_decoded
"""
from __future__ import annotations

import json
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]

# Category targets in LUFS for the clip at full slider. Voice is the reference; music sits ~6 LU under it and
# ambience ~10 LU under it before the default sliders (music 0.6 = -4.4 dB, ambience 0.5 = -6 dB) take them
# further down. Short SFX use the loudest 400 ms block (momentary max) rather than the gated integral.
TARGETS = {"voice": -16.0, "music": -23.0, "amb": -26.0, "sfx": -18.0}
MAX_GAIN = 9.0    # never lift a clip more than this (noise floor)
MAX_CUT = -15.0
PEAK_CEIL = -1.0  # dBFS: the gain is capped so the clip peak stays under this
MIN_LOOP_SECS = 8.0  # same as Sound.MIN_LOOP_SECS
DEFAULT_SLIDER ={"voice": 0.9, "music": 0.6, "amb": 0.5, "sfx": 0.8}


def _read(path: Path) -> tuple[np.ndarray, int]:
    with wave.open(str(path), "rb") as w:
        rate, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
        x = np.frombuffer(w.readframes(n), dtype=np.int16).astype(np.float64) / 32768.0
    return x.reshape(-1, ch), rate


def _biquad_response(b, a, w):
    z = np.exp(-1j * w)
    return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)


def _k_weight(x: np.ndarray, rate: int) -> np.ndarray:
    """K-weighting (shelf + RLB high-pass) applied in the frequency domain; coefficients per BS.1770 for any rate."""
    # stage 1: high shelf
    f0, g, q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    k = np.tan(np.pi * f0 / rate)
    vh = 10 ** (g / 20)
    vb = vh ** 0.4996667741545416
    a0 = 1 + k / q + k * k
    b1 = [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0]
    a1 = [1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    # stage 2: high-pass
    f0, q = 38.13547087602444, 0.5003270373238773
    k = np.tan(np.pi * f0 / rate)
    a0 = 1 + k / q + k * k
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    n = x.shape[0]
    nfft = 1 << int(np.ceil(np.log2(max(n, 2) * 2)))
    w = 2 * np.pi * np.fft.rfftfreq(nfft)
    h = _biquad_response(b1, a1, w) * _biquad_response(b2, a2, w)
    spec = np.fft.rfft(x, n=nfft, axis=0) * h[:, None]
    return np.fft.irfft(spec, n=nfft, axis=0)[:n]


def measure(path: Path) -> dict:
    x, rate = _read(path)
    dur = x.shape[0] / rate
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    out = {"secs": round(dur, 2), "peak_db": round(20 * np.log10(max(peak, 1e-9)), 1)}
    if x.shape[0] < rate * 0.05:
        out.update(lufs=None, mmax=None)
        return out
    y = _k_weight(x, rate)
    blk, hop = int(0.4 * rate), int(0.1 * rate)
    if y.shape[0] < blk:
        y = np.pad(y, ((0, blk - y.shape[0]), (0, 0)))
    ms = []
    for s in range(0, y.shape[0] - blk + 1, hop):
        ms.append(float(np.sum(np.mean(y[s:s + blk] ** 2, axis=0))))
    ms = np.array(ms)
    lk = -0.691 + 10 * np.log10(np.maximum(ms, 1e-12))
    gated = ms[lk > -70]
    if gated.size == 0:
        out.update(lufs=None, mmax=None)
        return out
    rel = -0.691 + 10 * np.log10(np.mean(gated)) - 10
    gated2 = ms[(lk > -70) & (lk > rel)]
    out["lufs"] = round(-0.691 + 10 * np.log10(np.mean(gated2)), 1)
    out["mmax"] = round(float(np.max(lk)), 1)
    return out


def category(rel: str) -> str:
    base = rel.split("__")[-1]
    if rel.startswith("voice"):
        return "voice"
    for c in ("music", "amb", "sfx"):
        if base.startswith(c + "_"):
            return c
    return "other"


def main() -> None:
    src = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "tools/audio/_decoded")
    rows = []
    for p in sorted(src.glob("*.wav")):
        rel = p.name[:-4]  # e.g. raw__music_hub.ogg  /  voice__npc__ayyub_g1.ogg
        m = measure(p)
        cat = category(rel)
        level = m["mmax"] if cat == "sfx" else m["lufs"]
        gain = 0.0
        if level is not None and cat in TARGETS:
            gain = TARGETS[cat] - level
            gain = min(gain, PEAK_CEIL - m["peak_db"])
            gain = float(np.clip(gain, MAX_CUT, MAX_GAIN))
        rows.append({"file": rel, "cat": cat, **m, "gain": round(gain, 1)})

    # Only clips the game actually plays: raw/<base> overrides assets/audio/<base> (Sound._stream), except a
    # music/amb drop-in shorter than MIN_LOOP_SECS, which Sound ignores in favour of the long synthesised loop.
    def base_of(f: str) -> str:
        return f.split("__")[-1].split(".")[0]

    raw_win = set()
    for r in rows:
        if r["file"].startswith("raw__"):
            short_loop = r["cat"] in ("music", "amb") and r["secs"] < MIN_LOOP_SECS
            if short_loop:
                r["used"] = False
            else:
                r["used"] = True
                raw_win.add(base_of(r["file"]))
    for r in rows:
        if "used" not in r:
            r["used"] = not ("__" not in r["file"] and base_of(r["file"]) in raw_win)

    levels = {}
    for r in rows:
        if not r["used"] or r["cat"] == "other":
            continue
        key = r["file"].replace("__", "/")  # path under res://assets/audio/
        if abs(r["gain"]) >= 0.5:
            levels[key] = r["gain"]
    (ROOT / "game/data/audio_levels.json").write_text(
        json.dumps({"_doc": "V12.7 per-clip gain dB from tools/audio/loudness.py; Sound applies it at play time",
                    "targets_lufs": TARGETS, "gain_db": levels}, indent=1, ensure_ascii=False), encoding="utf-8")

    def stats(cat: str, key: str, after: bool) -> str:
        vals = [r[key] + (r["gain"] if after else 0) for r in rows
                if r["used"] and r["cat"] == cat and r[key] is not None]
        if not vals:
            return "-"
        return f"{min(vals):.1f} / {np.median(vals):.1f} / {max(vals):.1f} (spread {max(vals) - min(vals):.1f} LU, n={len(vals)})"

    lines = ["# Audio loudness audit (V12.7)", "",
             "Measured with `tools/audio/loudness.py` (ITU-R BS.1770-4 K-weighted, gated integrated loudness; SFX use the "
             "loudest 400 ms block). Audio is decoded by Godot itself (`tools/audio/decode_audio.gd`), so ogg files are "
             "measured exactly as played. No ffmpeg on this machine; numbers reproduce with the two commands in the "
             "script header.", "",
             "Targets at full slider: " + ", ".join(f"{k} {v} LUFS" for k, v in TARGETS.items()) +
             f". Gain is capped at +{MAX_GAIN} / {MAX_CUT} dB and by the clip peak ({PEAK_CEIL} dBFS).", "",
             "## Spread per category (min / median / max), clips the game plays", "",
             "| category | before | after per-clip gain |", "|---|---|---|"]
    for c in ("voice", "music", "amb", "sfx"):
        key = "mmax" if c == "sfx" else "lufs"
        lines.append(f"| {c} | {stats(c, key, False)} | {stats(c, key, True)} |")
    lines += ["", "Effective level with the default sliders after gain (target spacing): " +
              ", ".join(f"{c} {TARGETS[c] + 20 * np.log10(DEFAULT_SLIDER[c]):.1f}" for c in TARGETS) + " LUFS.", "",
              "## Every clip", "", "| file | cat | secs | peak dBFS | LUFS | max 400ms | gain dB | used |",
              "|---|---|---|---|---|---|---|---|"]
    for r in rows:
        why = "yes" if r["used"] else ("no (one-shot < 8 s, synth loop used)" if r["file"].startswith("raw__")
                                       else "no (raw/ override)")
        lines.append(f"| {r['file']} | {r['cat']} | {r['secs']} | {r['peak_db']} | {r['lufs']} | {r['mmax']} | "
                     f"{r['gain']} | {why} |")
    (ROOT / "docs/AUDIO_LOUDNESS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    for c in ("voice", "music", "amb", "sfx"):
        key = "mmax" if c == "sfx" else "lufs"
        print(c, "before", stats(c, key, False), "| after", stats(c, key, True))
    print("levels", len(levels), "of", sum(1 for r in rows if r["used"]))


if __name__ == "__main__":
    main()
