"""V17.3 live voice for free-form NPC replies.

POST /tts turns a reply the client already validated (schema + truth guard) into speech. Order: disk cache, then
Gemini TTS on every key in GEMINI_API_KEYS/GEMINI_API_KEY (each failing key is retried once after a short pause; a
second 429 parks it until the next UTC day), then the client's device voice, then text. edge-tts is a last resort
that is OFF unless ENABLE_EDGE_TTS=1. Seamlessness rules (docs/AI_SERVICE.md "Live voice"):
  * a circuit breaker per provider: TTS_BREAKER_FAILS failures in a row -> skip it for TTS_BREAKER_SECS;
  * the first provider gets at most TTS_PROVIDER_TIMEOUT s and the whole chain TTS_BUDGET s;
  * providers are raced in priority order (all start at once, the best one that finishes inside its own timeout
    wins), so a slow first provider costs no extra waiting;
  * every result is decoded, loudness-normalised to the same level and returned as mono 16-bit WAV, so a fallback
    voice is never louder or quieter than the first;
  * results are cached on disk by (npc, text), so a repeat line is instant and keeps the same timbre.
Nothing here raises to the caller: no audio means `None`, and the client stays on text (or its own engine voice).
"""
from __future__ import annotations

import asyncio
import base64
import hashlib
import io
import json
import os
import re
import time
import wave
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx

from .providers import gemini_keys_from_env

SAMPLE_RATE = 24000
TARGET_RMS_DBFS = -20.0  # same speech level whatever the provider
PEAK_CEILING_DBFS = -1.0
MAX_CHARS = 400
EDGE_VOICES = ("ar-EG-SalmaNeural", "ar-EG-ShakirNeural")
GEMINI_VOICES = ("Kore", "Aoede", "Leda", "Callirrhoe", "Charon", "Orus", "Fenrir", "Puck", "Iapetus", "Algenib")
_RATE = re.compile(r"^[+-]\d{1,2}%$")
_PITCH = re.compile(r"^[+-]\d{1,2}Hz$")
LOG_DIR = Path(__file__).resolve().parents[1] / "logs"


def _env_f(name: str, default: float) -> float:
    try:
        return float(os.environ.get(name, default))
    except ValueError:
        return default


@dataclass
class VoiceSpec:
    """How one character sounds. The client sends it from game/data/voice_profiles.json; values are checked."""

    edge: str = "ar-EG-ShakirNeural"
    gemini: str = "Charon"
    rate: str = "+0%"
    pitch: str = "+0Hz"
    style: str = ""  # short Arabic-free English hint for Gemini ("calm, slow"), never spoken

    @classmethod
    def clean(cls, d: dict | None) -> "VoiceSpec":
        d = d or {}
        v = cls()
        if d.get("edge") in EDGE_VOICES:
            v.edge = d["edge"]
        if d.get("gemini") in GEMINI_VOICES:
            v.gemini = d["gemini"]
        if isinstance(d.get("rate"), str) and _RATE.match(d["rate"]):
            v.rate = d["rate"]
        if isinstance(d.get("pitch"), str) and _PITCH.match(d["pitch"]):
            v.pitch = d["pitch"]
        style = str(d.get("style", ""))[:60]
        v.style = re.sub(r"[^a-z ,]", "", style.lower()).strip()
        return v

    def key(self) -> str:
        return f"{self.edge}|{self.gemini}|{self.rate}|{self.pitch}|{self.style}"


class Breaker:
    """Skip a provider for `cool` seconds after `fails` failures in a row (no repeated waiting on a dead one)."""

    def __init__(self, fails: int = 2, cool: float = 60.0):
        self.fails, self.cool = fails, cool
        self.count = 0
        self.open_until = 0.0

    def is_open(self, now: float | None = None) -> bool:
        return (now if now is not None else time.monotonic()) < self.open_until

    def ok(self) -> None:
        self.count = 0

    def fail(self) -> None:
        self.count += 1
        if self.count >= self.fails:
            self.open_until = time.monotonic() + self.cool
            self.count = 0


# ---------------------------------------------------------------- audio helpers (numpy only when present)

def pcm16_to_wav(pcm: bytes, rate: int = SAMPLE_RATE) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm)
    return buf.getvalue()


def normalise_wav(data: bytes) -> bytes:
    """Mono 16-bit WAV at TARGET_RMS_DBFS (speech-weighted: silent frames are ignored), peaks under the ceiling."""
    import numpy as np

    with wave.open(io.BytesIO(data), "rb") as w:
        rate, ch, width = w.getframerate(), w.getnchannels(), w.getsampwidth()
        raw = w.readframes(w.getnframes())
    if width != 2:
        return data
    x = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    return _norm_array(x, rate)


def _norm_array(x, rate: int) -> bytes:
    import numpy as np

    if x.size == 0:
        return pcm16_to_wav(b"", rate)
    frame = max(1, rate // 50)  # 20 ms
    n = x.size // frame
    if n > 0:
        fr = x[: n * frame].reshape(n, frame)
        e = np.sqrt((fr ** 2).mean(axis=1) + 1e-12)
        voiced = e[e > 10 ** (-45 / 20)]
        rms = float(np.sqrt((voiced ** 2).mean())) if voiced.size else float(e.mean())
    else:
        rms = float(np.sqrt((x ** 2).mean() + 1e-12))
    gain = 10 ** (TARGET_RMS_DBFS / 20) / max(rms, 1e-6)
    peak = float(np.abs(x).max()) * gain
    ceiling = 10 ** (PEAK_CEILING_DBFS / 20)
    if peak > ceiling:
        gain *= ceiling / peak
    y = np.clip(x * gain, -1.0, 1.0)
    return pcm16_to_wav((y * 32767).astype("<i2").tobytes(), rate)


def mp3_to_wav(mp3: bytes) -> bytes:
    """edge-tts gives MP3; libsndfile (>= 1.1, via soundfile) decodes it without ffmpeg."""
    import soundfile as sf

    x, rate = sf.read(io.BytesIO(mp3), dtype="float32", always_2d=True)
    return _norm_array(x.mean(axis=1), int(rate))


def wav_rms_dbfs(data: bytes) -> float:
    """Speech-weighted RMS of a WAV in dBFS (for tests and the latency/level report)."""
    import math

    import numpy as np

    with wave.open(io.BytesIO(data), "rb") as w:
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float32) / 32768.0
    frame = max(1, rate // 50)
    n = x.size // frame
    if n == 0:
        return -120.0
    e = np.sqrt((x[: n * frame].reshape(n, frame) ** 2).mean(axis=1) + 1e-12)
    voiced = e[e > 10 ** (-45 / 20)]
    rms = float(np.sqrt((voiced ** 2).mean())) if voiced.size else 1e-6
    return 20 * math.log10(max(rms, 1e-6))


# ---------------------------------------------------------------- providers

class GeminiTTS:
    """Gemini speech generation with key rotation. A 429 marks that key exhausted until the next UTC day."""

    name = "gemini"
    retry_pause = 0.4  # seconds before the one retry per key

    def __init__(self, keys: list[str] | None = None, model: str | None = None):
        self.keys = keys if keys is not None else gemini_keys_from_env()
        self.model = model or os.environ.get("GEMINI_TTS_MODEL", "gemini-3.8-flash-tts")
        self.exhausted: dict[int, float] = {}  # key index -> wall-clock time it is usable again
        self.dead: set[int] = set()
        self._next = 0

    def available(self) -> bool:
        now = time.time()
        return any(k not in self.dead and self.exhausted.get(k, 0) <= now for k in range(len(self.keys)))

    @staticmethod
    def next_utc_day() -> float:
        now = datetime.now(timezone.utc)
        return (now + timedelta(days=1)).replace(hour=0, minute=0, second=0, microsecond=0).timestamp()

    async def synth(self, text: str, voice: VoiceSpec, timeout: float) -> bytes:
        n = len(self.keys)
        if n == 0:
            raise RuntimeError("no gemini key")
        base = os.environ.get("GEMINI_BASE_URL", "https://generativelanguage.googleapis.com").rstrip("/")
        url = f"{base}/v1beta/models/{self.model}:generateContent"
        prompt = f"Read in Egyptian Arabic, {voice.style or 'natural'} tone: {text}"
        body = {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice.gemini}}},
            },
        }
        start, self._next = self._next, (self._next + 1) % n
        deadline = time.monotonic() + timeout
        last: Exception = RuntimeError("all gemini tts keys exhausted")
        todo = [(start + j) % n for j in range(n)]
        for attempt in range(2):  # second pass = one retry per failed key, after a short pause
            failed: list[int] = []
            for k in todo:
                if k in self.dead or self.exhausted.get(k, 0) > time.time():
                    continue
                left = deadline - time.monotonic()
                if left <= 0.05:
                    raise last
                try:
                    async with httpx.AsyncClient(timeout=left) as c:
                        r = await c.post(url, json=body, headers={"x-goog-api-key": self.keys[k]})
                    r.raise_for_status()
                    part = r.json()["candidates"][0]["content"]["parts"][0]["inlineData"]
                    pcm = base64.b64decode(part["data"])
                    rate = SAMPLE_RATE
                    m = re.search(r"rate=(\d+)", str(part.get("mimeType", "")))
                    if m:
                        rate = int(m.group(1))
                    return pcm16_to_wav(pcm, rate)
                except (httpx.HTTPError, KeyError, IndexError, ValueError) as e:
                    last = e
                    code = e.response.status_code if isinstance(e, httpx.HTTPStatusError) else 0
                    if code in (401, 403):
                        self.dead.add(k)
                    elif code == 429 and attempt == 1:
                        self.exhausted[k] = self.next_utc_day()
                    elif code in (400, 404):
                        raise
                    else:
                        failed.append(k)
            todo = failed
            if attempt == 0 and todo:
                await asyncio.sleep(min(self.retry_pause, max(0.0, deadline - time.monotonic())))
        raise last


class PiperTTS:
    """V19 local Arabic voice: Piper (ar_JO kareem) served by tools/voice_local/piper_server.py on this machine.
    Offline and free; female voices (edge Salma) get a +5 semitone shift, rate maps to speed. Env PIPER_URL."""

    name = "piper"

    def __init__(self, url: str | None = None):
        self.url = (url if url is not None else os.environ.get("PIPER_URL", "")).rstrip("/")

    def available(self) -> bool:
        return self.url != ""

    @staticmethod
    def params(voice: VoiceSpec) -> dict:
        steps = 5.0 if "Salma" in voice.edge else 0.0
        m = re.match(r"^([+-]\d+)%$", voice.rate or "")
        speed = 1.0 + (int(m.group(1)) / 100.0 if m else 0.0)
        return {"steps": steps, "speed": max(0.7, min(1.4, speed))}

    async def synth(self, text: str, voice: VoiceSpec, timeout: float) -> bytes:
        import httpx

        async with httpx.AsyncClient(timeout=timeout) as c:
            r = await c.post(self.url + "/synth", json={"text": text, **self.params(voice)})
        r.raise_for_status()
        if r.content[:4] != b"RIFF":
            raise RuntimeError("piper returned no WAV")
        return r.content


class EdgeTTS:
    """edge-tts (unofficial client of Microsoft Edge "Read aloud"; free, no key). ar-EG Salma/Shakir only."""

    name = "edge"

    def available(self) -> bool:
        try:
            import edge_tts  # noqa: F401
        except ImportError:
            return False
        return True

    async def synth(self, text: str, voice: VoiceSpec, timeout: float) -> bytes:
        import edge_tts

        com = edge_tts.Communicate(text, voice.edge, rate=voice.rate, pitch=voice.pitch)
        chunks: list[bytes] = []

        async def run() -> None:
            async for ch in com.stream():
                if ch.get("type") == "audio":
                    chunks.append(ch["data"])

        await asyncio.wait_for(run(), timeout)
        if not chunks:
            raise RuntimeError("edge-tts returned no audio")
        return b"".join(chunks)  # MP3; the service decodes + normalises


# ---------------------------------------------------------------- service

@dataclass
class TTSResult:
    wav: bytes
    source: str
    cached: bool
    ms: int
    tried: list[str] = field(default_factory=list)


class TTSService:
    def __init__(self, providers: list | None = None, cache_dir: Path | None = None, log: bool = True):
        if providers is None:
            providers = []
            edge_on = os.environ.get("ENABLE_EDGE_TTS") == "1"
            # V19: with a local Piper server the demo path is Piper only (no cloud voice); TTS_PROVIDERS overrides
            default = "piper" if os.environ.get("PIPER_URL") else "gemini,edge"
            for name in os.environ.get("TTS_PROVIDERS", default).split(","):
                name = name.strip()
                if name == "piper":
                    providers.append(PiperTTS())
                elif name == "gemini":
                    providers.append(GeminiTTS())
                elif name == "edge" and edge_on:
                    providers.append(EdgeTTS())
        self.providers = providers
        self.enabled = os.environ.get("TTS_ENABLED", "1") != "0"
        self.provider_timeout = _env_f("TTS_PROVIDER_TIMEOUT", 1.5)
        self.budget = _env_f("TTS_BUDGET", 2.5)
        self.late_timeout = _env_f("TTS_LATE_TIMEOUT", 15.0)
        fails = int(_env_f("TTS_BREAKER_FAILS", 2))
        cool = _env_f("TTS_BREAKER_SECS", 60.0)
        self.breakers = {p.name: Breaker(fails, cool) for p in providers}
        # each voice family gets its own cache, so a line cached in an old cloud voice never replays in Piper's place
        sub = "tts_piper" if providers and providers[0].name == "piper" else "tts"
        default_cache = Path(__file__).resolve().parents[1] / "cache" / sub
        self.cache_dir = cache_dir or Path(os.environ.get("TTS_CACHE_DIR", str(default_cache)))
        self.log = log
        self.stats: dict[str, int] = {}

    @staticmethod
    def cache_key(npc_id: str, text: str, voice: VoiceSpec) -> str:
        return hashlib.sha1(f"{npc_id}|{voice.key()}|{text.strip()}".encode("utf-8")).hexdigest()[:20]

    def status(self) -> dict:
        now = time.monotonic()
        return {
            "enabled": self.enabled,
            "providers": [
                {"name": p.name, "available": p.available(), "breaker_open": self.breakers[p.name].is_open(now)}
                for p in self.providers
            ],
            "budget_s": self.budget,
            "provider_timeout_s": self.provider_timeout,
        }

    def _usable(self) -> list:
        now = time.monotonic()
        return [p for p in self.providers if not self.breakers[p.name].is_open(now) and p.available()]

    async def _one(self, p, text: str, voice: VoiceSpec) -> bytes:
        # the task itself may run up to late_timeout (to fill the cache); the chain waits only provider_timeout
        raw = await asyncio.wait_for(p.synth(text, voice, self.late_timeout), self.late_timeout)
        return normalise_wav(raw) if raw[:4] == b"RIFF" else mp3_to_wav(raw)

    async def speak(self, npc_id: str, text: str, voice: VoiceSpec) -> TTSResult | None:
        t0 = time.monotonic()
        text = text.strip()[:MAX_CHARS]
        if not self.enabled or not text:
            return None
        key = self.cache_key(npc_id, text, voice)
        path = self.cache_dir / f"{key}.wav"
        if path.exists():
            res = TTSResult(path.read_bytes(), "cache", True, int((time.monotonic() - t0) * 1000))
            self._log(npc_id, text, res)
            return res
        order = self._usable()
        if not order:
            self._log(npc_id, text, None, int((time.monotonic() - t0) * 1000), [])
            return None
        tasks = {p.name: asyncio.create_task(self._one(p, text, voice)) for p in order}
        deadline = t0 + self.budget
        result: TTSResult | None = None
        tried: list[str] = []
        try:
            for i, p in enumerate(order):  # priority order: wait for the best provider still in the race
                tried.append(p.name)
                # the first provider gets provider_timeout; later ones (started at the same time) the rest of the budget
                until = min(deadline, t0 + self.provider_timeout) if i == 0 and len(order) > 1 else deadline  # a lone provider gets the whole budget
                left = until - time.monotonic()
                if left <= 0:
                    break
                try:
                    wav = await asyncio.wait_for(asyncio.shield(tasks[p.name]), left)
                except Exception:  # noqa: BLE001 - any provider failure just moves to the next one
                    self.breakers[p.name].fail()
                    continue
                self.breakers[p.name].ok()
                result = TTSResult(wav, p.name, False, int((time.monotonic() - t0) * 1000), tried)
                break
        finally:
            # Losers are not cancelled: a late answer still fills the disk cache, so the next time this line
            # (offline-bank lines repeat often) is instant. Measured live latency is 2-13 s (docs/VOICE_LIVE.md).
            for t in tasks.values():
                if not t.done():
                    t.add_done_callback(lambda t, path=path: self._late(t, path))
        if result is not None:
            try:
                self.cache_dir.mkdir(parents=True, exist_ok=True)
                path.write_bytes(result.wav)
            except OSError:
                pass
        self._log(npc_id, text, result, int((time.monotonic() - t0) * 1000), tried)
        return result

    def _late(self, task: asyncio.Task, path: Path) -> None:
        if task.cancelled() or task.exception() is not None or path.exists():
            return
        try:
            self.cache_dir.mkdir(parents=True, exist_ok=True)
            path.write_bytes(task.result())
            self.stats["late_cached"] = self.stats.get("late_cached", 0) + 1
        except OSError:
            pass

    def _log(self, npc_id: str, text: str, res: TTSResult | None, ms: int = 0, tried: list | None = None) -> None:
        src = res.source if res else "none"
        self.stats[src] = self.stats.get(src, 0) + 1
        if not self.log:
            return
        try:
            LOG_DIR.mkdir(parents=True, exist_ok=True)
            row = {
                "t": time.time(), "kind": "tts", "npc": npc_id, "chars": len(text), "source": src,
                "ms": res.ms if res else ms, "tried": (res.tried if res and res.tried else tried) or [],
            }
            with open(LOG_DIR / "tts.jsonl", "a", encoding="utf-8") as f:
                f.write(json.dumps(row) + "\n")
        except OSError:
            pass
