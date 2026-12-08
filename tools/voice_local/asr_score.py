"""Round-trip check: Whisper transcribes each sample; report char error rate vs the source line."""
import sys, re, unicodedata
import numpy as np, soundfile as sf, torch, torchaudio.functional as AF
from pathlib import Path
from faster_whisper import WhisperModel
sys.path.insert(0, str(Path(__file__).parent))
from lines import LINES
def norm(s):
    s = "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c))
    s = re.sub("[إأآا]", "ا", s); s = s.replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^ء-ي]", "", s)
def cer(a, b):
    d = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        prev, d[0] = d[0], i
        for j, cb in enumerate(b, 1):
            prev, d[j] = d[j], min(d[j] + 1, d[j-1] + 1, prev + (ca != cb))
    return d[len(b)] / max(1, len(a))
m = WhisperModel("small", device="cpu", compute_type="int8")
src = {w: t for w, t in LINES}
for p in sorted(Path(sys.argv[1]).glob(sys.argv[2])):
    who = next((w for w in src if p.stem.endswith(w)), None)
    if not who: continue
    a, sr = sf.read(str(p), dtype="float32")
    if a.ndim > 1: a = a.mean(1)
    a = AF.resample(torch.from_numpy(a), sr, 16000).numpy()
    segs, _ = m.transcribe(a, language="ar")
    hyp = "".join(s.text for s in segs)
    print(f"{p.name}\tCER {cer(norm(src[who]), norm(hyp)):.2f}\t{hyp.strip()}")
