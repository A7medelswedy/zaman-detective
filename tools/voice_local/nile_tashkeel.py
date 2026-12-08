r"""V21 voice A/B: does tashkeel help NileTTS pronounce our lines? Same 4 lines, same seed, 3 text versions each.

  plain   : the line as the game stores it
  tashkeel: hand-written diacritics (Egyptian vowels for the dialect lines, MSA i'rab for Tariq)
  cairo   : dialect lines spelled the way Cairo says them (ق -> أ where said so, ع for "على", short vowels marked);
            Tariq speaks MSA, so his cairo take is the tashkeel text again

  D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/nile_tashkeel.py <out_dir>
"""
import sys
import time
from pathlib import Path

import soundfile as sf
import torch

sys.path.insert(0, str(Path(__file__).parent))
from cbx_samples import LINES, ROOT  # noqa: E402
from nile_samples import _sf_load  # noqa: E402

PLAIN = dict(LINES)
TASHKEEL = {
    "oba": "أَنَا أُوبَا. رُمْحِي مَا يْخِيبْشْ. اِسْأَلْ عَنِ الصِّيدْ، مِشْ عَنِ اللِّيلْ يَا غَرِيبْ.",
    "neferet": "مَاعَتْ شَاهْدَة عَلَيَّا، أَنَا كُنْتْ فِي الْمَعْبَدْ وَقْتِ الْغُرُوبْ.",
    "umm_hamdan": "أَهْلًا يَا ضَنَايَا. أَنَا أُمّ حَمْدَانْ، وِدَهْ بِيتْ جِدِّي، وَقْفْ أَصِيلْ مِنْ أَيَّامِ الْخَلِيفَة.",
    "tariq": "الْبِضَاعَةُ بِضَاعَتِي وَالْخَتْمُ خَتْمِي، وَمَنْ عِنْدَهُ بَيِّنَةٌ فَلْيَأْتِ بِهَا إِلَى الْقَاضِي.",
}
CAIRO = {
    "oba": "أنا أوبا. رُمحي ما يخيبش. إسأل عَ الصيد، مِش عَ الليل يا غَريب.",
    "neferet": "ماعَت شاهدة عَلَيّا، أنا كُنت في المَعبد وأت الغُروب.",
    "umm_hamdan": "أهلاً يا ضَنايا. أنا أمّ حَمدان، ودَه بيت جِدّي، وأف أصيل مِن أيّام الخَليفة.",
    "tariq": TASHKEEL["tariq"],
}
VARIANTS = {"plain": PLAIN, "tashkeel": TASHKEEL, "cairo": CAIRO}
OUT = Path(sys.argv[1])


def main() -> None:
    import torchaudio

    torchaudio.load = _sf_load
    from huggingface_hub import snapshot_download
    from TTS.tts.configs.xtts_config import XttsConfig
    from TTS.tts.models.xtts import Xtts

    d = Path(snapshot_download("KickItLikeShika/NileTTS-XTTS"))
    cfg = XttsConfig()
    cfg.load_json(str(d / "config.json"))
    model = Xtts.init_from_config(cfg)
    model.load_checkpoint(cfg, checkpoint_path=str(d / "model.pth"), vocab_path=str(d / "vocab.json"),
                          use_deepspeed=False)
    model.to("cpu").eval()  # the GPU is busy training
    OUT.mkdir(parents=True, exist_ok=True)
    for npc in PLAIN:
        a, sr = sf.read(str(ROOT / f"game/assets/audio/voice/npc/{npc}_g1.ogg"))
        ref = OUT / f"_ref_{npc}.wav"
        sf.write(str(ref), a, sr)
        lat, emb = model.get_conditioning_latents(audio_path=str(ref), gpt_cond_len=6, max_ref_length=30,
                                                  sound_norm_refs=False)
        ref.unlink()
        for tag, lines in VARIANTS.items():
            torch.manual_seed(7)  # same sampling noise for every version: only the text differs
            t0 = time.time()
            out = model.inference(text=lines[npc], language="ar", gpt_cond_latent=lat, speaker_embedding=emb,
                                  temperature=0.7)
            sf.write(str(OUT / f"{npc}_{tag}.wav"), out["wav"], 24000)
            print(f"{npc}_{tag}.wav {time.time() - t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
