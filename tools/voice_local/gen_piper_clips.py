"""V19: voice the fixed lines that have no clip yet with the local Piper server (tools/voice_local/piper_server.py).

Writes Ogg Vorbis at the voice target (-16 LUFS, peak <= -1 dBFS) with the same normalise() as the other clips.
Never overwrites an existing clip (the owner's rule: old greetings and the original intro narration stay).

  python tools/voice_local/gen_piper_clips.py [--url http://127.0.0.1:8765]
"""
import argparse
import hashlib
import json
import sys
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from gen_free_audio import normalise  # noqa: E402

VOICE = ROOT / "game/assets/audio/voice"
# (file, text, semitones, speed). Archivist and narrator: the male Piper voice, a little slower (solemn).
ITEMS = [
    ("intro/intro_v19_01.ogg", "في الأرشيف، الورق مش بيتحرق. الورق بيتعدّل.", 0, 0.92),
    ("intro/intro_v19_02.ogg", "حبر لسه مبلول على وثيقة عمرها ألف سنة.", 0, 0.92),
    ("intro/intro_v19_03.ogg", "اللي كتبها مش عايز يسرق حاجة... عايز يغيّر حاجة.", 0, 0.92),
    ("intro/intro_v19_04.ogg", "البوابة اتشقّت، والأمين مالحقش يوقفه.", 0, 0.92),
    ("intro/intro_v19_05.ogg", "وانت وقعت في النص.", 0, 0.92),
]
HUB = [
    "جزء البوابة الأول رجع. والعلامة اللي على حجر النار... محفورة بإزميل معدن، مش كده؟ امسك الخيط. العصر الجاي فيه كتابة وكهنة وفرعون، والكدبة هناك بتتكتب على بردي. كمّل.",
    "الحبر... سابق زمنه بألف سنة. والسطر الصغير على حافة البردية من الشمال، شفته؟ أنا عارف مين كان بيحب يكتب بالطريقة دي. بس كمّل الأول.",
]


def voice_id(text: str) -> str:  # same as Sound.voice_id in game/scripts (sha1 of the stripped line, 10 hex)
    return "voice_" + hashlib.sha1(text.strip().encode("utf-8")).hexdigest()[:10]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8765")
    a = ap.parse_args()
    items = ITEMS + [(voice_id(t) + ".ogg", t, 0, 0.95) for t in HUB]
    for rel, text, steps, speed in items:
        out = VOICE / rel
        if out.exists():
            print("keep", rel)
            continue
        body = json.dumps({"text": text, "steps": steps, "speed": speed}).encode("utf-8")
        req = urllib.request.Request(a.url + "/synth", body, {"Content-Type": "application/json"})
        wav = urllib.request.urlopen(req, timeout=60).read()
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td) / "x.wav"
            tmp.write_bytes(wav)
            info = normalise(tmp, out, -16.0, -1.0)
        print("wrote", rel, info["secs"], "s", info["lufs"], "LUFS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
