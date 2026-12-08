"""V17.3: measure the live voice chain on real providers and write docs/VOICE_LIVE.md.

    python tools/qa/tts_latency.py            (about 1-2 minutes; needs internet; loads backend/.env itself)

For each sample reply it measures, with a fresh cache: each provider alone (no budget, real time to audio), then
the real chain (1.5 s per provider, 2.5 s total, raced) and a repeat (disk cache). Also the loudness of every
result after normalisation (spread between providers). Never prints a key.
"""
import asyncio
import json
import os
import statistics
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))
try:
    from dotenv import load_dotenv

    load_dotenv(ROOT / "backend" / ".env")
except ImportError:
    pass

from app.tts import EdgeTTS, GeminiTTS, TTSService, VoiceSpec, wav_rms_dbfs  # noqa: E402

SAMPLES = [
    ("oba", "أنا أوبا. رمحي ما يخيبش. اسأل عن الصيد، مش عن الليل يا غريب."),
    ("tita", "ابني كان بردان... كنت عند النهر بجمع الجذور، بس."),
    ("senenmut", "يشهد رع أني كنت في بيت الكتبة أنسخ البرديات حتى الغروب."),
    ("meryt", "الخبز طازة النهارده، والجعة باردة، اسأل اللي انت عايزه."),
    ("tariq", "البضاعة دي جت من الإسكندرية، والميزان شاهد على أمانتي."),
    ("qadi_ibrahim", "البيّنة على من ادّعى، واليمين على من أنكر. هات دليلك."),
]


def profiles() -> dict:
    return json.loads((ROOT / "game" / "data" / "voice_profiles.json").read_text(encoding="utf-8"))["npcs"]


async def alone(p, text, voice, svc) -> tuple[float, float | None, str]:
    t0 = time.monotonic()
    try:
        wav = await svc._one(p, text, voice)
        return time.monotonic() - t0, wav_rms_dbfs(wav), "ok"
    except Exception as e:  # noqa: BLE001
        return time.monotonic() - t0, None, type(e).__name__ + (f" {e.response.status_code}" if hasattr(e, "response") else "")


async def main() -> None:
    prof = profiles()
    gem, edge = GeminiTTS(), EdgeTTS()
    rows, chain_rows = [], []
    with tempfile.TemporaryDirectory() as tmp:
        free = TTSService([gem, edge], cache_dir=Path(tmp) / "a", log=False)
        free.provider_timeout = 20.0  # provider alone: real time to audio
        for npc, text in SAMPLES:
            v = VoiceSpec.clean(prof[npc])
            for p in (gem, edge):
                if p is gem and not gem.keys:
                    rows.append((npc, p.name, None, None, "no key"))
                    continue
                secs, lu, status = await alone(p, text, v, free)
                rows.append((npc, p.name, secs, lu, status))
        chain = TTSService([GeminiTTS(), EdgeTTS()], cache_dir=Path(tmp) / "b", log=False)
        firsts = []
        for npc, text in SAMPLES:
            v = VoiceSpec.clean(prof[npc])
            t0 = time.monotonic()
            r = await chain.speak(npc, text, v)
            firsts.append((npc, text, v, r.source if r else "none", time.monotonic() - t0))
        await asyncio.sleep(15)  # late answers keep running in the background and fill the cache
        for npc, text, v, src, first in firsts:
            t0 = time.monotonic()
            r2 = await chain.speak(npc, text, v)
            chain_rows.append((npc, src, first, r2.source if r2 else "none", time.monotonic() - t0))
    write(rows, chain_rows, len(gem.keys))


def fmt(x, n=2):
    return "-" if x is None else f"{x:.{n}f}"


def write(rows, chain_rows, nkeys) -> None:
    out = ["# V17.3 live voice: measured latency and loudness", "",
           f"Measured {time.strftime('%Y-%m-%d %H:%M')} by `python tools/qa/tts_latency.py` on the dev laptop "
           f"(home internet). Gemini keys configured: {nkeys}. Reproduce with the same command.", "",
           "## Each provider alone (no timeout; time from request to normalised WAV)", "",
           "| npc | provider | seconds | speech RMS dBFS | result |", "|---|---|---|---|---|"]
    for npc, p, s, lu, st in rows:
        out.append(f"| {npc} | {p} | {fmt(s)} | {fmt(lu, 1)} | {st} |")
    for name in ("gemini", "edge"):
        ok = [s for _, p, s, _, st in rows if p == name and st == "ok"]
        if ok:
            out.append("")
            out.append(f"- {name}: {len(ok)}/{len(SAMPLES)} ok, median {statistics.median(ok):.2f} s, max {max(ok):.2f} s")
    lus = [lu for *_, lu, st in rows if st == "ok" and lu is not None]
    if lus:
        out.append(f"- loudness after normalisation: spread {max(lus) - min(lus):.2f} dB over {len(lus)} results "
                   "(target -20 dBFS speech RMS)")
    out += ["", "## The real chain (first provider 1.5 s, total 2.5 s, raced in order): fresh cache, then the same line 15 s later", "",
            "| npc | first: source | first: seconds | repeat: source | repeat: seconds |", "|---|---|---|---|---|"]
    for npc, s1, t1, s2, t2 in chain_rows:
        out.append(f"| {npc} | {s1} | {t1:.2f} | {s2} | {t2:.3f} |")
    firsts = [r[2] for r in chain_rows]
    spoke = sum(1 for r in chain_rows if r[1] != "none")
    out += ["", f"- chain voiced {spoke}/{len(chain_rows)} new lines inside the budget; worst {max(firsts):.2f} s; "
            f"repeats served from cache in at most {max(r[4] for r in chain_rows) * 1000:.0f} ms.",
            "- Added latency for the player: none for the text (it is shown first, voice starts when ready). In the "
            "client the cloud gets 2.0 s, then the device voice; anything later than 2.5 s is skipped for that reply.",
            ""]
    path = ROOT / "docs" / "VOICE_LIVE.md"
    path.write_text("\n".join(out), encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}: chain {spoke}/{len(chain_rows)}, worst {max(firsts):.2f} s")


if __name__ == "__main__":
    os.environ.setdefault("PYTHONIOENCODING", "utf-8")
    asyncio.run(main())
