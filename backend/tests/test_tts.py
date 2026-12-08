"""V17.3 live voice chain (backend part): order, breaker, budget, key rotation, loudness, cache, endpoint."""
import asyncio
import base64
import io
import math
import struct
import time
import wave

import httpx
import pytest
from fastapi.testclient import TestClient

from app import main
from app.tts import Breaker, GeminiTTS, TTSService, VoiceSpec, pcm16_to_wav, wav_rms_dbfs


def tone(amp: float, secs: float = 0.5, rate: int = 24000) -> bytes:
    n = int(secs * rate)
    pcm = b"".join(struct.pack("<h", int(amp * 32767 * math.sin(2 * math.pi * 220 * i / rate))) for i in range(n))
    return pcm16_to_wav(pcm, rate)


class Fake:
    def __init__(self, name, delay=0.0, fail=False, amp=0.5):
        self.name, self.delay, self.fail, self.amp, self.calls = name, delay, fail, amp, 0

    def available(self):
        return True

    async def synth(self, text, voice, timeout):
        self.calls += 1
        await asyncio.sleep(self.delay)
        if self.fail:
            raise RuntimeError("down")
        return tone(self.amp)


def svc(tmp_path, *providers, timeout=0.3, budget=0.5):
    s = TTSService(list(providers), cache_dir=tmp_path, log=False)
    s.provider_timeout, s.budget, s.late_timeout = timeout, budget, 1.0
    return s


def run(c):
    return asyncio.run(c)


def test_first_provider_wins_when_fast(tmp_path):
    r = run(svc(tmp_path, Fake("gemini"), Fake("edge")).speak("oba", "أنا أوبا", VoiceSpec()))
    assert r.source == "gemini"


def test_falls_to_next_when_first_fails_or_is_slow(tmp_path):
    r = run(svc(tmp_path, Fake("gemini", fail=True), Fake("edge")).speak("oba", "سطر", VoiceSpec()))
    assert r.source == "edge"
    t0 = time.monotonic()
    r = run(svc(tmp_path / "b", Fake("gemini", delay=5), Fake("edge")).speak("oba", "سطر", VoiceSpec()))
    assert r.source == "edge" and time.monotonic() - t0 < 0.45  # raced: the slow one costs only its timeout


def test_total_budget_and_none(tmp_path):
    t0 = time.monotonic()
    r = run(svc(tmp_path, Fake("gemini", delay=5), Fake("edge", delay=5)).speak("oba", "سطر", VoiceSpec()))
    assert r is None and time.monotonic() - t0 < 0.6


def test_circuit_breaker_skips_dead_provider(tmp_path):
    a, b = Fake("gemini", fail=True), Fake("edge")
    s = svc(tmp_path, a, b)
    for i in range(4):
        run(s.speak("oba", f"سطر {i}", VoiceSpec()))
    assert a.calls == 2 and s.breakers["gemini"].is_open()
    br = Breaker(2, 0.0)
    br.fail()
    br.fail()
    assert not br.is_open(time.monotonic() + 0.01)


def test_loudness_is_the_same_across_providers(tmp_path):
    loud = run(svc(tmp_path / "a", Fake("gemini", amp=0.9)).speak("oba", "سطر", VoiceSpec()))
    quiet = run(svc(tmp_path / "b", Fake("edge", amp=0.05)).speak("oba", "سطر", VoiceSpec()))
    assert abs(wav_rms_dbfs(loud.wav) - wav_rms_dbfs(quiet.wav)) < 1.0


def test_cache_by_text_and_npc(tmp_path):
    a = Fake("edge")
    s = svc(tmp_path, a)
    run(s.speak("oba", "سطر", VoiceSpec()))
    r = run(s.speak("oba", "سطر", VoiceSpec()))
    assert r.cached and a.calls == 1
    run(s.speak("tita", "سطر", VoiceSpec()))
    assert a.calls == 2


def test_voice_spec_is_sanitised():
    v = VoiceSpec.clean({"edge": "en-US-Evil", "rate": "+500%", "pitch": "-6Hz", "style": "calm; DROP"})
    assert v.edge == "ar-EG-ShakirNeural" and v.rate == "+0%" and v.pitch == "-6Hz" and v.style == "calm drop"


def test_gemini_429_retries_once_then_parks_key_and_rotates(monkeypatch):
    calls = []

    async def post(self, url, json=None, headers=None):
        key = headers["x-goog-api-key"]
        calls.append(key)
        req = httpx.Request("POST", url)
        if key == "k1":
            return httpx.Response(429, request=req, text="quota per day")
        data = base64.b64encode(b"\x00\x00" * 100).decode()
        part = {"inlineData": {"mimeType": "audio/L16;codec=pcm;rate=24000", "data": data}}
        return httpx.Response(200, request=req, json={"candidates": [{"content": {"parts": [part]}}]})

    monkeypatch.setattr(httpx.AsyncClient, "post", post)
    g = GeminiTTS(keys=["k1", "k2"])
    g.retry_pause = 0.0
    wav = run(g.synth("سطر", VoiceSpec(), 1.0))
    assert wav[:4] == b"RIFF" and calls == ["k1", "k2"]
    assert 0 not in g.exhausted  # another key answered: no retry needed yet
    only = GeminiTTS(keys=["k1"])
    only.retry_pause = 0.0
    calls.clear()
    with pytest.raises(httpx.HTTPStatusError):
        run(only.synth("سطر", VoiceSpec(), 1.0))
    assert calls == ["k1", "k1"] and only.exhausted[0] > time.time() + 60  # one retry, then parked
    g.exhausted[0] = only.exhausted[0]
    g._next = 0
    calls.clear()
    run(g.synth("سطر", VoiceSpec(), 1.0))
    assert calls == ["k2"]


def test_endpoint_returns_wav_or_204(tmp_path, monkeypatch):
    monkeypatch.setattr(main, "tts_service", svc(tmp_path, Fake("edge")))
    c = TestClient(main.app)
    r = c.post("/tts", json={"npc_id": "oba", "text": "أنا أوبا", "voice": {"edge": "ar-EG-ShakirNeural"}})
    assert r.status_code == 200 and r.headers["x-tts-source"] == "edge" and r.content[:4] == b"RIFF"
    with wave.open(io.BytesIO(r.content)) as w:
        assert w.getnchannels() == 1 and w.getsampwidth() == 2
    monkeypatch.setattr(main, "tts_service", svc(tmp_path / "x", Fake("edge", fail=True)))
    assert c.post("/tts", json={"npc_id": "oba", "text": "سطر جديد"}).status_code == 204
    assert c.post("/tts", json={"npc_id": "../x", "text": "سطر"}).status_code == 422
    assert "tts" in c.get("/health").json()["layers"]


def test_late_answer_fills_the_cache_for_next_time(tmp_path):
    async def go():
        a = Fake("edge", delay=0.7)
        s = svc(tmp_path, a)
        first = await s.speak("oba", "سطر متأخر", VoiceSpec())
        await asyncio.sleep(0.5)  # the late answer lands meanwhile
        again = await s.speak("oba", "سطر متأخر", VoiceSpec())
        return first, again, a.calls

    first, again, calls = run(go())
    assert first is None and again.cached and calls == 1


def test_edge_tts_is_off_unless_enabled(monkeypatch, tmp_path):
    monkeypatch.delenv("TTS_PROVIDERS", raising=False)
    monkeypatch.delenv("ENABLE_EDGE_TTS", raising=False)
    assert [p.name for p in TTSService(cache_dir=tmp_path).providers] == ["gemini"]
    monkeypatch.setenv("ENABLE_EDGE_TTS", "1")
    assert [p.name for p in TTSService(cache_dir=tmp_path).providers] == ["gemini", "edge"]


def test_piper_is_the_only_voice_when_a_local_server_is_set(monkeypatch, tmp_path):
    """V19: with PIPER_URL the demo path is local Piper only (no Gemini call); TTS_PROVIDERS still overrides."""
    from app.tts import PiperTTS

    monkeypatch.delenv("TTS_PROVIDERS", raising=False)
    monkeypatch.setenv("PIPER_URL", "http://127.0.0.1:8765")
    svc = TTSService(cache_dir=tmp_path, log=False)
    assert [p.name for p in svc.providers] == ["piper"]
    monkeypatch.delenv("PIPER_URL")
    assert "piper" not in [p.name for p in TTSService(cache_dir=tmp_path, log=False).providers]
    assert PiperTTS.params(VoiceSpec(edge="ar-EG-SalmaNeural"))["steps"] == 5.0
    assert PiperTTS.params(VoiceSpec(edge="ar-EG-ShakirNeural", rate="+10%")) == {"steps": 0.0, "speed": 1.1}


def test_piper_provider_posts_to_the_local_server(monkeypatch):
    from app.tts import PiperTTS

    wav = tone(0.3)
    seen = {}

    def handler(req: httpx.Request) -> httpx.Response:
        seen["path"], seen["body"] = req.url.path, req.content
        return httpx.Response(200, content=wav)

    real = httpx.AsyncClient
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kw: real(transport=httpx.MockTransport(handler), **kw))
    out = asyncio.run(PiperTTS("http://127.0.0.1:8765").synth("أهلاً", VoiceSpec(), 2.0))
    assert out[:4] == b"RIFF" and seen["path"] == "/synth"
