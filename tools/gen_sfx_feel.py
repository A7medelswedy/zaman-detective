"""Generate the V8.6 game-feel SFX (own procedural audio, CC0): step, whoosh, portal, page, card.

Usage: python tools/gen_sfx_feel.py [out_dir]   (default game/assets/audio)
"""

import math
import random
import struct
import sys
import wave
from pathlib import Path

SR = 22050
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "game/assets/audio")


def save(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s / peak * 0.8)) * 32767)) for s in samples))


def lowpass(x, a):
    y, out = 0.0, []
    for s in x:
        y += a * (s - y)
        out.append(y)
    return out


rnd = random.Random(86)
n = int(SR * 0.09)
save("sfx_step.wav", lowpass([rnd.uniform(-1, 1) * math.exp(-40 * i / SR) for i in range(n)], 0.25))

n = int(SR * 0.5)
save(
    "sfx_whoosh.wav",
    lowpass([rnd.uniform(-1, 1) * math.sin(math.pi * i / n) ** 2 for i in range(n)], 0.18),
)

n = int(SR * 1.6)
ph = 0.0
buf = []
for i in range(n):
    t = i / n
    f = 120 + 900 * t * t
    ph += 2 * math.pi * f / SR
    buf.append((math.sin(ph) + 0.4 * math.sin(ph * 1.5) + 0.2 * rnd.uniform(-1, 1)) * math.sin(math.pi * t) ** 1.5)
save("sfx_portal.wav", buf)

n = int(SR * 0.22)
save("sfx_page.wav", lowpass([rnd.uniform(-1, 1) * math.sin(math.pi * i / n) for i in range(n)], 0.5))

n = int(SR * 0.5)
save(
    "sfx_card.wav",
    [(math.sin(2 * math.pi * 392 * i / SR) + 0.5 * math.sin(2 * math.pi * 588 * i / SR)) * math.exp(-5 * i / SR) for i in range(n)],
)
print("ok")
