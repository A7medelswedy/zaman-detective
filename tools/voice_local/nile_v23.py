r"""V23 voice: the owner found v22 (low temperature, best-of-12 by Whisper) less natural than v21 tashkeel.
So: the exact v21 tashkeel setup (same text, temperature 0.7, greeting reference, gpt_cond_len 6, seed 7) next to
the same text with only these word fixes: اللَّيْل / الْخَيْل, no vowel on a final ه / ة, and a respelling of ماعت.

  D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/nile_v23.py <out_dir>     (NILE_DIR = slim checkpoint)
"""
import os
import re
import sys
import time
from pathlib import Path

import soundfile as sf
import torch

sys.path.insert(0, str(Path(__file__).parent))
from cbx_samples import ROOT  # noqa: E402
from nile_samples import _sf_load  # noqa: E402
from nile_tashkeel import TASHKEEL  # noqa: E402  the v21 text, unchanged

# targeted word fixes only (whole words, applied to the v21 text)
FIXES = {
    "اللِّيلْ": "اللَّيْلْ",
    "الْخِيلْ": "الْخَيْلْ",
    "مَاعَتْ": "مَاعِتْ",  # Maat: heard as "مع"; a clearer second vowel
    "شَاهْدَة": "شَاهْدَه",
    "الْخَلِيفَة": "الْخَلِيفَه",
    "وِدَهْ": "وِدَه",
    "الْبِضَاعَةُ": "الْبِضَاعَة",
    "عِنْدَهُ": "عِنْدُه",
    "بَيِّنَةٌ": "بَيِّنَة",
}


def fixed(text: str) -> str:
    out = []
    for tok in re.split(r"(\s+|[.،])", text):
        out.append(FIXES.get(tok, tok))
    return "".join(out)


def main() -> None:
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    import torchaudio

    torchaudio.load = _sf_load
    from huggingface_hub import snapshot_download
    from TTS.tts.configs.xtts_config import XttsConfig
    from TTS.tts.models.xtts import Xtts

    d = Path(os.environ.get("NILE_DIR") or snapshot_download("KickItLikeShika/NileTTS-XTTS"))
    cfg = XttsConfig()
    cfg.load_json(str(d / "config.json"))
    model = Xtts.init_from_config(cfg)
    model.load_checkpoint(cfg, checkpoint_path=str(d / "model.pth"), vocab_path=str(d / "vocab.json"),
                          use_deepspeed=False)
    model.to("cpu").eval()
    for npc, text in TASHKEEL.items():
        a, sr = sf.read(str(ROOT / f"game/assets/audio/voice/npc/{npc}_g1.ogg"))
        ref = out_dir / f"_ref_{npc}.wav"
        sf.write(str(ref), a, sr)
        lat, emb = model.get_conditioning_latents(audio_path=str(ref), gpt_cond_len=6, max_ref_length=30,
                                                  sound_norm_refs=False)
        ref.unlink()
        for tag, t in (("v21", text), ("v21_fix", fixed(text))):
            torch.manual_seed(7)
            t0 = time.time()
            res = model.inference(text=t, language="ar", gpt_cond_latent=lat, speaker_embedding=emb,
                                  temperature=0.7)
            sf.write(str(out_dir / f"{npc}_{tag}.wav"), res["wav"], 24000)
            print(f"{npc}_{tag}.wav {time.time() - t0:.1f}s | {t}", flush=True)


if __name__ == "__main__":
    main()
