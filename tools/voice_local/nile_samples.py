r"""V19 voice trial: Nile-XTTS (KickItLikeShika/NileTTS-XTTS, XTTS-v2 fine-tuned on 38 h of Egyptian Arabic;
card licence Apache-2.0, base weights under the Coqui Public Model License, accepted by the owner on 8 Dec).
Clones each character's own greeting voice (game/assets/audio/voice/npc/<npc>_g1.ogg). Samples only.

  D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/nile_samples.py <out_dir>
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
    x, sr = sf.read(str(path), dtype="float32", always_2d=True)
    return torch.from_numpy(x.T.copy()), sr


def main() -> None:
    import torchaudio

    torchaudio.load = _sf_load  # torchaudio >= 2.9 would need FFmpeg DLLs to read audio
    from huggingface_hub import snapshot_download
    from TTS.tts.configs.xtts_config import XttsConfig
    from TTS.tts.models.xtts import Xtts

    d = Path(snapshot_download("KickItLikeShika/NileTTS-XTTS"))
    cfg = XttsConfig()
    cfg.load_json(str(d / "config.json"))
    model = Xtts.init_from_config(cfg)
    model.load_checkpoint(cfg, checkpoint_path=str(d / "model.pth"), vocab_path=str(d / "vocab.json"),
                          use_deepspeed=False)
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    model.to(dev).eval()
    for npc, text in LINES:
        a, sr = sf.read(str(ROOT / f"game/assets/audio/voice/npc/{npc}_g1.ogg"))
        ref = OUT / f"_ref_{npc}.wav"
        sf.write(str(ref), a, sr)
        t0 = time.time()
        lat, emb = model.get_conditioning_latents(audio_path=str(ref), gpt_cond_len=6, max_ref_length=30,
                                                  sound_norm_refs=False)
        out = model.inference(text=text, language="ar", gpt_cond_latent=lat, speaker_embedding=emb,
                              temperature=0.7)
        sf.write(str(OUT / f"nile_{npc}.wav"), out["wav"], 24000)
        ref.unlink()
        print(f"nile_{npc}.wav {time.time() - t0:.1f}s on {dev}", flush=True)


if __name__ == "__main__":
    main()
