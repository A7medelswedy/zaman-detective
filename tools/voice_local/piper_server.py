"""V19 local Arabic voice server (Piper, offline). Runs from its own venv on D: so the backend venv stays small.

  D:\\zaman-tts\\venv\\Scripts\\python.exe tools/voice_local/piper_server.py --voice D:\\zaman-tts\\voices\\ar_JO-kareem-medium.onnx

GET  /health                      -> {"ok": true, "voice": ...}
POST /synth {"text", "steps", "speed"} -> audio/wav (22.05 kHz mono)
  steps: pitch shift in semitones (female/younger characters ~ +5), speed: 1.0 = normal, 1.1 = 10% faster.
Listens on 127.0.0.1 only. The backend calls it through PiperTTS (backend/app/tts.py, env PIPER_URL).
"""
import argparse
import io
import json
import threading
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np
from piper import PiperVoice, SynthesisConfig

LOCK = threading.Lock()  # one synthesis at a time on the onnxruntime session


def synth(voice, text: str, steps: float, speed: float) -> bytes:
    """Pitch by resampling: synthesize k times slower, then play k times faster (same length, pitch * k).
    Pure numpy, a few ms; formants move too, which reads as a lighter/female voice for steps ~ +5."""
    k = 2.0 ** (steps / 12.0)
    cfg = SynthesisConfig(length_scale=k / max(0.7, min(1.4, speed)))
    buf = io.BytesIO()
    with LOCK:
        with wave.open(buf, "wb") as wf:
            voice.synthesize_wav(text, wf, syn_config=cfg)
    if abs(steps) < 0.1:
        return buf.getvalue()
    buf.seek(0)
    with wave.open(buf, "rb") as rf:
        sr = rf.getframerate()
        a = np.frombuffer(rf.readframes(rf.getnframes()), dtype=np.int16).astype(np.float32)
    idx = np.arange(0, len(a) - 1, k)
    y = np.interp(idx, np.arange(len(a)), a)
    out = io.BytesIO()
    with wave.open(out, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(np.clip(y, -32768, 32767).astype(np.int16).tobytes())
    return out.getvalue()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", required=True)
    ap.add_argument("--port", type=int, default=8765)
    args = ap.parse_args()
    voice = PiperVoice.load(args.voice)
    synth(voice, "أهلاً", 0, 1.0)  # warm up so the first real line is fast

    class H(BaseHTTPRequestHandler):
        def _send(self, code: int, body: bytes, ctype: str) -> None:
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):  # noqa: N802
            body = json.dumps({"ok": True, "voice": args.voice}).encode()
            self._send(200 if self.path == "/health" else 404, body, "application/json")

        def do_POST(self):  # noqa: N802
            if self.path != "/synth":
                return self._send(404, b"{}", "application/json")
            try:
                n = int(self.headers.get("Content-Length", "0"))
                req = json.loads(self.rfile.read(min(n, 8192)).decode("utf-8"))
                text = str(req.get("text", "")).strip()[:400]
                if not text:
                    return self._send(400, b"{}", "application/json")
                wav = synth(voice, text, float(req.get("steps", 0)), float(req.get("speed", 1.0)))
                self._send(200, wav, "audio/wav")
            except Exception as e:  # noqa: BLE001
                self._send(500, json.dumps({"error": str(e)[:200]}).encode(), "application/json")

        def log_message(self, *a):
            pass

    print(f"piper voice server on 127.0.0.1:{args.port}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", args.port), H).serve_forever()


if __name__ == "__main__":
    main()
