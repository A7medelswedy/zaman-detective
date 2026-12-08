"""Synthesize original (own, CC0) music loops, ambience and SFX as 16-bit mono WAV. Stdlib only."""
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
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.8 * 32767)) for s in samples))


def tone(f, d, vol=1.0, kind="sine", decay=4.0):
    n = int(SR * d)
    out = []
    for i in range(n):
        t = i / SR
        ph = 2 * math.pi * f * t
        if kind == "sine":
            s = math.sin(ph)
        elif kind == "square":
            s = 0.5 if math.sin(ph) > 0 else -0.5
        else:
            s = math.sin(ph) + 0.4 * math.sin(2 * ph)
        a = min(1, i / (SR * 0.005)) * math.exp(-decay * t / d)
        out.append(s * a * vol)
    return out


def mix(parts, total):
    buf = [0.0] * int(SR * total)
    for start, snd in parts:
        o = int(SR * start)
        for i, s in enumerate(snd):
            if o + i < len(buf):
                buf[o + i] += s
    return buf


def layer_notes(scale, base, beat, total, rnd, octave, density, dur, vol, kind):
    """One melodic layer: random notes from a scale (semitones above base)."""
    parts = []
    for k in range(int(total / beat)):
        if rnd.random() < density:
            f = base * octave * 2 ** (rnd.choice(scale) / 12)
            parts.append((k * beat, tone(f, beat * dur, vol, kind, 3.0)))
    return parts


def music(name, scale, base, bpm, seed, drone):
    """Layered loop: bass drone + slow pad chords + plucked arpeggio + sparse high lead.
    Scales are maqam/pentatonic (semitone steps); 32 beats so the loop is long enough not to nag."""
    rnd = random.Random(seed)
    beat = 60 / bpm
    total = beat * 32
    parts = [(0, tone(base / 2, total, 0.35, "sine", 0.0))]
    if drone:
        parts.append((0, tone(base / 2 * 1.5, total, 0.2, "sine", 0.0)))
    for k in range(0, 32, 8):  # pad: scale degrees 1, 3, 5 held for 8 beats
        for deg in (0, 2, 4):
            f = base * 2 ** (scale[deg % len(scale)] / 12)
            parts.append((k * beat, tone(f, beat * 8, 0.12, "sine", 0.6)))
    parts += layer_notes(scale, base, beat, total, rnd, 1, 0.7, 1.6, 0.4, "soft")  # arpeggio
    parts += layer_notes(scale, base, beat * 2, total, rnd, 2, 0.4, 2.4, 0.22, "sine")  # high lead
    buf = mix(parts, total)
    fade = int(SR * 0.05)  # fade edges so the loop is click-free
    for i in range(fade):
        g = i / fade
        buf[i] *= g
        buf[-1 - i] *= g
    save(name, buf)


def lowpass(x, a):
    y, out = 0.0, []
    for s in x:
        y += a * (s - y)
        out.append(y)
    return out


def noise(n, rnd):
    return [rnd.uniform(-1, 1) for _ in range(n)]


def loopify(buf, fade_s=0.5):
    """Cross-fade the tail into the head so the loop has no seam."""
    f = int(SR * fade_s)
    head, tail, body = buf[:f], buf[-f:], buf[f:-f]
    blend = [h * (i / f) + t * (1 - i / f) for i, (h, t) in enumerate(zip(head, tail))]
    return blend + body


def ambience(name, kind, seed, secs=8):
    """Procedural ambience loops: fire, wind, river, market, lanterns, crowd."""
    rnd = random.Random(seed)
    n = int(SR * (secs + 1))
    if kind == "wind":
        base = lowpass(noise(n, rnd), 0.04)
        out = [b * (0.6 + 0.4 * math.sin(2 * math.pi * 0.2 * i / SR)) for i, b in enumerate(base)]
    elif kind == "river":
        base = lowpass(noise(n, rnd), 0.15)
        out = [b * (0.7 + 0.3 * math.sin(2 * math.pi * 0.9 * i / SR + 2 * math.sin(i / SR))) for i, b in enumerate(base)]
    elif kind == "fire":
        out = [x * 0.15 for x in lowpass(noise(n, rnd), 0.1)]
        for _ in range(int(secs * 14)):  # random crackles
            o = rnd.randrange(0, n - 400)
            v = rnd.uniform(0.3, 1.0)
            for j in range(rnd.randrange(60, 300)):
                out[o + j] += rnd.uniform(-1, 1) * v * math.exp(-j / 60)
    elif kind == "lanterns":  # soft metallic chimes + faint creak
        out = [0.0] * n
        for _ in range(int(secs * 0.8)):
            o = rnd.randrange(0, n - SR)
            f = rnd.choice([1175, 1319, 1568, 1760])
            for j, s in enumerate(tone(f, 0.7, 0.35, "sine", 6)):
                out[o + j] += s
        out = [a + b * 0.05 for a, b in zip(out, lowpass(noise(n, rnd), 0.02))]
    elif kind == "crowd":  # murmur: band-limited noise with syllable-like pulses
        base = lowpass(noise(n, rnd), 0.25)
        out = [b * (0.5 + 0.5 * abs(math.sin(2 * math.pi * 3.3 * i / SR + math.sin(i / 900)))) for i, b in enumerate(base)]
    else:  # market: crowd murmur + sparse bright clinks
        base = lowpass(noise(n, rnd), 0.22)
        out = [b * (0.5 + 0.5 * abs(math.sin(2 * math.pi * 2.7 * i / SR + math.sin(i / 700)))) for i, b in enumerate(base)]
        for _ in range(int(secs * 1.2)):
            o = rnd.randrange(0, n - SR // 2)
            f = rnd.choice([2200, 2640, 3100])
            for j, s in enumerate(tone(f, 0.12, 0.25, "sine", 8)):
                out[o + j] += s
    save(name, loopify(out))


music("music_prehistoric.wav", [0, 3, 5, 7, 10], 110, 70, 1, False)  # minor pentatonic
music("music_pharaonic.wav", [0, 1, 4, 5, 7, 8, 11], 130.8, 80, 2, True)  # hijaz-like
music("music_fatimid.wav", [0, 2, 3, 6, 7, 8, 11], 123.5, 90, 3, True)  # nahawand/hijaz mix
music("music_hub.wav", [0, 4, 7, 11, 12], 98, 60, 4, True)

save("sfx_click.wav", tone(900, 0.06, 1, "square", 6))
save("sfx_blip.wav", tone(620, 0.03, 1, "square", 5))
save("sfx_clue.wav", mix([(0, tone(880, 0.15, 1, "soft")), (0.1, tone(1320, 0.3, 1, "soft"))], 0.45))
save("sfx_correct.wav", mix([(0, tone(523, 0.15)), (0.12, tone(659, 0.15)), (0.24, tone(784, 0.4))], 0.7))
save("sfx_wrong.wav", mix([(0, tone(220, 0.2, 1, "square")), (0.15, tone(165, 0.35, 1, "square"))], 0.55))
save("sfx_objection.wav", mix([(0, tone(300, 0.1, 1, "square", 2)), (0.1, tone(450, 0.35, 1, "square", 3))], 0.5))
_r = random.Random(9)
save(
    "sfx_gavel.wav",
    [(_r.uniform(-1, 1) + math.sin(2 * math.pi * 90 * i / SR)) * math.exp(-18 * i / SR) for i in range(int(SR * 0.3))],
)

for _i, _k in enumerate(["wind", "river", "fire", "lanterns", "crowd", "market"]):
    ambience("amb_%s.wav" % _k, _k, 20 + _i)
