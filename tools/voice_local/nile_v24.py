r"""V24 voice: NileTTS candidates for the clips whose source tool is not recorded (NPC *_t threatened, *_f farewell,
tutorial lines). Originals are NOT touched: candidates go to <out_dir>, the owner picks by ear.

Settings = v21 (the owner's pick): temperature 0.7, gpt_cond_len 6, each character cloned from its own greeting
(<npc>_g1.ogg); tutorial lines cloned from the intro narrator (intro_01.ogg). Text = hand tashkeel with the v23 word
rules (sun-letter shadda, no vowel on a final ه / ة). Up to 3 takes (seeds 7, 8, 9); the FIRST take that passes QA
is kept (no best-of-N chasing of the metric, which made v22 less natural).

QA per take: Whisper CER vs the line <= 0.30; no word repeated back-to-back (stutter); speech rate 6-18 letters/s
(too slow = stretched words); silence trimmed to 80 ms at both ends; loudness matched to the original clip.

  D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/nile_v24.py <out_dir>     (NILE_DIR = slim checkpoint)
"""
import json
import os
import re
import sys
import time
import unicodedata
from pathlib import Path

import numpy as np
import soundfile as sf
import torch

sys.path.insert(0, str(Path(__file__).parent))
from cbx_samples import ROOT  # noqa: E402
from nile_samples import _sf_load  # noqa: E402

VOICE = ROOT / "game/assets/audio/voice"
# file -> (reference clip, tashkeel text). Lines from content/offline/*.yaml where the clip matched one; others
# from the clip's own Whisper transcript, corrected by hand.
LINES = {
    "npc/ayyub_f.ogg": ("npc/ayyub_g1.ogg", "اللَّهُ يُوَفِّقْ."),
    "npc/hasan_f.ogg": ("npc/hasan_g1.ogg", "اللَّه يِسَلِّمَكْ."),
    "npc/nassim_f.ogg": ("npc/nassim_g1.ogg", "اللَّهُ يُعِينُ عَلَى الْحَقّ."),
    "npc/qadi_ibrahim_f.ogg": ("npc/qadi_ibrahim_g1.ogg", "اللَّهُ يُوَفِّقُكَ فِي طَلَبِ الْحَقّ."),
    "npc/tariq_f.ogg": ("npc/tariq_g1.ogg", "عَلَى سَلَامَتِكْ، وَفَّقَ اللَّهُ الْجَمِيعْ."),
    "npc/umm_hamdan_f.ogg": ("npc/umm_hamdan_g1.ogg", "اللَّه مَعَاكْ، وِنِفْسِي تِسَاعِدْنَا."),
    "npc/bata_t.ogg": ("npc/bata_g1.ogg", "لَا تَضْرِبْنِي يَا سَيِّدِي! سَأَقُولُ لَكَ كُلَّ مَا أَعْرِفْ!"),
    "npc/gaba_t.ogg": ("npc/gaba_g1.ogg", "أَنَا ضَيْفْ! لَا تُؤْذِنِي، أَرْجُوكْ!"),
    "npc/hori_t.ogg": ("npc/hori_g1.ogg", "أَتُهَدِّدُنِي؟ عِنْدِي مِئَةُ رَجُلٍ يَكْسِرُونَ عِظَامَكْ."),
    "npc/kabo_t.ogg": ("npc/kabo_g1.ogg", "أَتُهَدِّدُ كَبِيرَ الْقَبِيلَه؟ اُخْرُجْ مِنْ أَمَامِ النَّارْ!"),
    "npc/khenti_t.ogg": ("npc/khenti_g1.ogg", "تُهَدِّدُ كَاهِنًا فِي مَعْبَدِه؟ اِحْذَرْ غَضَبَ الْآلِهَه."),
    "npc/meryt_t.ogg": ("npc/meryt_g1.ogg", "لَا تُؤْذُونِي، أَنَا امْرَأَةٌ عَجُوزْ. سَأَقُولُ مَا أَعْرِفْ."),
    "npc/mimo_t.ogg": ("npc/mimo_g1.ogg", "لَا تَضْرِبْنِي! سَأَقُولُ لَكَ كُلَّ شَيْءْ."),
    "npc/neferet_t.ogg": ("npc/neferet_g1.ogg", "مَاعِتْ تَعْرِفُ الصَّادِقَ مِنَ الْكَاذِبْ، فَلَا تُهَدِّدْنِي."),
    "npc/oba_t.ogg": ("npc/oba_g1.ogg", "أَنْتَ تُهَدِّدُنِي؟ أَنَا أَقْوَى مِنْكْ، اِبْعُدْ عَنِّي."),
    "npc/ptahmose_t.ogg": ("npc/ptahmose_g1.ogg", "لَا دَاعِيَ لِلتَّهْدِيدْ. نَبِيلِي لَهُ مِنَ الْأَصْدِقَاءِ مَا يَكْفِي."),
    "npc/ramo_t.ogg": ("npc/ramo_g1.ogg", "لَا تَقْتَرِبْ مِنْ أَدَوَاتِي! عِنْدِي سِكِّينٌ حَادّ."),
    "npc/senenmut_t.ogg": ("npc/senenmut_g1.ogg", "أَتُهَدِّدُ كَاتِبًا فِي حَضْرَةِ الْأَهْرَامْ؟ مَاعِتْ تَشْهَدُ عَلَى وَقَاحَتِكْ!"),
    "npc/sosa_t.ogg": ("npc/sosa_g1.ogg", "التَّهْدِيدُ لَا يَشْفِي أَحَدًا. اِبْتَعِدْ."),
    "npc/tita_t.ogg": ("npc/tita_g1.ogg", "لَا تْهَدِّدْنِي، أَرْجُوكْ. أَنَا مَا عْمِلْتِشْ حَاجَه."),
    "tutorial/tutorial_move.ogg": ("intro/intro_01.ogg", "تَحَرَّكْ فِي الْمَكَانْ، ثُمَّ اقْتَرِبْ مِمَّنْ حَوْلَكْ."),
    "tutorial/tutorial_talk.ogg": ("intro/intro_01.ogg", "اِضْغَطْ إِي لِتَتَحَدَّثْ. النَّاسُ يَكْذِبُونَ أَحْيَانًا، فَاسْأَلْهُمْ بِحَذَرْ."),
    "tutorial/tutorial_clue.ogg": ("intro/intro_01.ogg", "اِفْحَصْ مَا حَوْلَكْ؛ الدَّلِيلُ هُوَ مَا يَكْسِرُ الْكِذْبَه."),
    "tutorial/tutorial_confront.ogg": ("intro/intro_01.ogg", "وَاجِهِ الْكِذْبَةَ بِالدَّلِيلِ الَّذِي يُكَذِّبُهَا."),
    "tutorial/tutorial_board.ogg": ("intro/intro_01.ogg", "اِفْتَحِ الدَّفْتَرْ: الْأَدِلَّةُ تَتَجَمَّعُ هُنَا عَلَى لَوْحَةِ الْقَضِيَّه."),
    "tutorial/tutorial_accuse.ogg": ("intro/intro_01.ogg", "وَحِينَ تَكْتَمِلُ الصُّورَه، اِتَّهِمِ الْفَاعِلَ بِدَلِيلِهِ وَدَافِعِه."),
}
MAX_CER, MIN_RATE, MAX_RATE = 0.30, 6.0, 18.0


def norm(s: str) -> str:
    s = "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c))
    s = re.sub("[إأآا]", "ا", s).replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^ء-ي]", "", s)


def cer(a: str, b: str) -> float:
    d = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        prev, d[0] = d[0], i
        for j, cb in enumerate(b, 1):
            prev, d[j] = d[j], min(d[j] + 1, d[j - 1] + 1, prev + (ca != cb))
    return d[len(b)] / max(1, len(a))


def stutter(heard: str) -> bool:
    w = [norm(x) for x in heard.split() if norm(x)]
    return any(w[i] == w[i + 1] for i in range(len(w) - 1))


def trim(x: np.ndarray, sr: int, pad: float = 0.08) -> np.ndarray:
    env = np.abs(x)
    thr = max(1e-4, env.max() * 10 ** (-40 / 20))
    idx = np.where(env > thr)[0]
    if idx.size == 0:
        return x
    a, b = max(0, idx[0] - int(pad * sr)), min(len(x), idx[-1] + int(pad * sr))
    return x[a:b]


def rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(np.square(x))) + 1e-9)


def main() -> None:
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    import torchaudio
    import torchaudio.functional as AF

    torchaudio.load = _sf_load
    from faster_whisper import WhisperModel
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
    asr = WhisperModel("small", device="cpu", compute_type="int8")
    report = []
    latents = {}
    for rel, (ref_rel, text) in LINES.items():
        if ref_rel not in latents:
            a, sr = sf.read(str(VOICE / ref_rel))
            ref = out_dir / "_ref.wav"
            sf.write(str(ref), a, sr)
            latents[ref_rel] = model.get_conditioning_latents(audio_path=str(ref), gpt_cond_len=6,
                                                              max_ref_length=30, sound_norm_refs=False)
            ref.unlink()
        lat, emb = latents[ref_rel]
        orig, osr = sf.read(str(VOICE / rel), dtype="float32")
        if orig.ndim > 1:
            orig = orig.mean(1)
        letters = len(norm(text))
        kept = None
        takes = []
        for seed in (7, 8, 9):
            torch.manual_seed(seed)
            t0 = time.time()
            wav = np.asarray(model.inference(text=text, language="ar", gpt_cond_latent=lat, speaker_embedding=emb,
                                             temperature=0.7)["wav"], dtype="float32")
            wav = trim(wav, 24000)
            wav = np.clip(wav * (rms(orig) / rms(wav)), -0.98, 0.98)
            secs = len(wav) / 24000
            a16 = AF.resample(torch.from_numpy(wav), 24000, 16000).numpy()
            heard = "".join(s.text for s in asr.transcribe(a16, language="ar")[0]).strip()
            c = cer(norm(text), norm(heard))
            rate = letters / max(0.1, secs)
            fails = [f for f, bad in (("cer", c > MAX_CER), ("stutter", stutter(heard)),
                                      ("slow", rate < MIN_RATE), ("fast", rate > MAX_RATE)) if bad]
            takes.append({"seed": seed, "cer": round(c, 3), "secs": round(secs, 2), "rate": round(rate, 1),
                          "heard": heard, "fails": fails, "gen_s": round(time.time() - t0, 1)})
            print(rel, json.dumps(takes[-1], ensure_ascii=False), flush=True)
            if not fails:
                kept = wav
                break
        name = rel.replace("/", "__").replace(".ogg", ".wav")
        if kept is not None:
            sf.write(str(out_dir / name), kept, 24000)
        report.append({"file": rel, "text": text, "orig_secs": round(len(orig) / osr, 2), "kept": kept is not None,
                       "takes": takes})
    (out_dir / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    failed = [r["file"] for r in report if not r["kept"]]
    print("DONE kept", len(report) - len(failed), "of", len(report), "| failed all takes:", failed, flush=True)


if __name__ == "__main__":
    main()
