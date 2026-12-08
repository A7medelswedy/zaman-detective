"""Peak / RMS level (dBFS) and length of every synthesised WAV. Usage: python tools/qa/wav_levels.py"""
import array
import glob
import math
import os
import wave

for f in sorted(glob.glob("game/assets/audio/*.wav")):
    w = wave.open(f)
    a = array.array("h", w.readframes(w.getnframes()))
    peak = max(map(abs, a), default=0) or 1
    sample = a[::7]
    rms = math.sqrt(sum(x * x for x in sample) / len(sample)) or 1
    print(os.path.basename(f), w.getnchannels(), w.getframerate(),
          "peak", round(20 * math.log10(peak / 32768), 1),
          "rms", round(20 * math.log10(rms / 32768), 1),
          "secs", round(w.getnframes() / w.getframerate(), 1))
