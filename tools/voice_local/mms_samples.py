"""Meta MMS-TTS Arabic (facebook/mms-tts-ara, CC-BY-NC 4.0) samples for real game lines."""
import sys, time
from pathlib import Path
import torch, numpy as np, soundfile as sf
from transformers import VitsModel, AutoTokenizer
sys.path.insert(0, str(Path(__file__).parent))
from lines import LINES
OUT = Path(sys.argv[1])
tok = AutoTokenizer.from_pretrained("facebook/mms-tts-ara")
model = VitsModel.from_pretrained("facebook/mms-tts-ara")
torch.manual_seed(7)
for i, (who, text) in enumerate(LINES, 1):
    t0 = time.time()
    inp = tok(text, return_tensors="pt")
    with torch.no_grad():
        wav = model(**inp).waveform[0].numpy()
    p = OUT / f"mms_ara_{i}_{who}.wav"
    sf.write(p, wav, model.config.sampling_rate)
    print(f"{p.name}: {time.time()-t0:.2f}s")
