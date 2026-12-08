r"""V19 voice trial: Coqui XTTS-v2 (Coqui Public Model License, non-commercial; accepted by the owner on 8 Dec)
cloning each character's own greeting voice (game/assets/audio/voice/npc/<npc>_g1.ogg). Samples only.

  set COQUI_TOS_AGREED=1 & D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/xtts_samples.py <out_dir>
"""
import sys
import time
from pathlib import Path

import soundfile as sf
import torch

sys.path.insert(0, str(Path(__file__).parent))
from cbx_samples import LINES, ROOT  # same characters and lines as the Chatterbox trial

OUT = Path(sys.argv[1])


def _sf_load(path, *a, **k):
    """torchaudio >= 2.9 needs torchcodec (+ FFmpeg DLLs) to read audio; soundfile reads WAV/OGG without them."""
    x, sr = sf.read(str(path), dtype="float32", always_2d=True)
    return torch.from_numpy(x.T.copy()), sr


def main() -> None:
    import torchaudio

    torchaudio.load = _sf_load
    from TTS.api import TTS

    dev = "cuda" if torch.cuda.is_available() else "cpu"
    tts = TTS("tts_models/multilingual/multi-dataset/xtts_v2").to(dev)
    for npc, text in LINES:
        a, sr = sf.read(str(ROOT / f"game/assets/audio/voice/npc/{npc}_g1.ogg"))
        ref = OUT / f"_ref_{npc}.wav"
        sf.write(str(ref), a, sr)
        t0 = time.time()
        tts.tts_to_file(text=text, speaker_wav=str(ref), language="ar", file_path=str(OUT / f"xtts_{npc}.wav"))
        ref.unlink()
        print(f"xtts_{npc}.wav {time.time() - t0:.1f}s on {dev}", flush=True)


if __name__ == "__main__":
    main()
