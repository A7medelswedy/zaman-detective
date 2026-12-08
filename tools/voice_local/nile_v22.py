r"""V22 voice: NileTTS with the pronunciation pass (ar_pron.prepare), several sampling settings and takes per line,
best take picked by Whisper. Writes the winners + a scores table; candidates go to <out>/_takes.

  D:\zaman-tts\venv\Scripts\python.exe tools/voice_local/nile_v22.py <out_dir> [--takes 3]

Settings tried (XTTS inference knobs): temperature, top_p, repetition_penalty, and the reference length
(the greeting alone vs greeting + the threatened clip, more audio to clone from).
"""
import argparse
import json
import re
import sys
import time
import unicodedata
from pathlib import Path

import numpy as np
import soundfile as sf
import torch

sys.path.insert(0, str(Path(__file__).parent))
from ar_pron import prepare  # noqa: E402
from cbx_samples import LINES, ROOT  # noqa: E402
from nile_samples import _sf_load  # noqa: E402

# hand-written source tashkeel, Egyptian vowels for the dialect lines, MSA for Tariq; ar_pron fixes the rest
SOURCE = {
    "oba": "أَنَا أُوبَا. رُمْحِي مَا يِخِيبْش. اِسْأَل عَنِ الصِّيد، مِش عَنِ اللَّيْل يَا غَرِيب.",
    "neferet": "مَاعَت شَاهْدَة عَلَيَّا، أَنَا كُنْت فِي الْمَعْبَد وَقْت الْغُرُوب.",
    "umm_hamdan": "أَهْلًا يَا ضَنَايَا. أَنَا أُمّ حَمْدَان، وِدَه بَيْت جِدِّي، وَقْف أَصِيل مِن أَيَّام الْخَلِيفَة.",
    "tariq": "الْبِضَاعَةُ بِضَاعَتِي وَالْخَتْمُ خَتْمِي، وَمَنْ عِنْدَهُ بَيِّنَةٌ فَلْيَأْتِ بِهَا إِلَى الْقَاضِي.",
}
SETTINGS = {
    "t70": dict(temperature=0.7, top_p=0.85, repetition_penalty=10.0, ref="g1"),
    "t45": dict(temperature=0.45, top_p=0.7, repetition_penalty=10.0, ref="g1"),
    "t55r": dict(temperature=0.55, top_p=0.8, repetition_penalty=5.0, ref="g1"),
    "t55long": dict(temperature=0.55, top_p=0.8, repetition_penalty=10.0, ref="g1+t"),
}
PLAIN = dict(LINES)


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


def ref_audio(npc: str, kind: str, out: Path) -> Path:
    parts = []
    for k in kind.split("+"):
        f = ROOT / f"game/assets/audio/voice/npc/{npc}_{k}.ogg"
        if f.exists():
            a, sr = sf.read(str(f), dtype="float32")
            if a.ndim > 1:
                a = a.mean(1)
            if parts and sr != parts[0][1]:
                continue
            parts.append((a, sr))
    a = np.concatenate([p[0] for p in parts] + []) if len(parts) > 1 else parts[0][0]
    ref = out / f"_ref_{npc}_{kind.replace('+', '_')}.wav"
    sf.write(str(ref), a, parts[0][1])
    return ref


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("--takes", type=int, default=3)
    a = ap.parse_args()
    import torchaudio
    import torchaudio.functional as AF

    torchaudio.load = _sf_load
    from faster_whisper import WhisperModel
    from huggingface_hub import snapshot_download
    from TTS.tts.configs.xtts_config import XttsConfig
    from TTS.tts.models.xtts import Xtts

    # NILE_DIR: a slim copy (weights only, 2.1 GB) of the 5.6 GB checkpoint, which also holds the optimizer state
    import os
    d = Path(os.environ.get("NILE_DIR") or snapshot_download("KickItLikeShika/NileTTS-XTTS"))
    cfg = XttsConfig()
    cfg.load_json(str(d / "config.json"))
    model = Xtts.init_from_config(cfg)
    model.load_checkpoint(cfg, checkpoint_path=str(d / "model.pth"), vocab_path=str(d / "vocab.json"),
                          use_deepspeed=False)
    model.to("cpu").eval()  # the GPU is busy training
    asr = WhisperModel("small", device="cpu", compute_type="int8")
    takes = a.out / "_takes"
    takes.mkdir(parents=True, exist_ok=True)
    rows = []
    for npc, src in SOURCE.items():
        text = prepare(src)
        lat_cache = {}
        best = None
        for tag, st in SETTINGS.items():
            if st["ref"] not in lat_cache:
                ref = ref_audio(npc, st["ref"], takes)
                lat_cache[st["ref"]] = model.get_conditioning_latents(
                    audio_path=str(ref), gpt_cond_len=12, max_ref_length=30, sound_norm_refs=False)
                ref.unlink()
            lat, emb = lat_cache[st["ref"]]
            for seed in range(a.takes):
                torch.manual_seed(seed)
                t0 = time.time()
                out = model.inference(text=text, language="ar", gpt_cond_latent=lat, speaker_embedding=emb,
                                      temperature=st["temperature"], top_p=st["top_p"],
                                      repetition_penalty=st["repetition_penalty"])
                wav = np.asarray(out["wav"], dtype="float32")
                f = takes / f"{npc}_{tag}_s{seed}.wav"
                sf.write(str(f), wav, 24000)
                a16 = AF.resample(torch.from_numpy(wav), 24000, 16000).numpy()
                hyp = "".join(s.text for s in asr.transcribe(a16, language="ar")[0]).strip()
                row = {"npc": npc, "setting": tag, "seed": seed, "cer": round(cer(norm(PLAIN[npc]), norm(hyp)), 3),
                       "secs": round(len(wav) / 24000, 1), "gen_s": round(time.time() - t0, 1), "heard": hyp,
                       "file": f.name}
                rows.append(row)
                print(json.dumps(row, ensure_ascii=False), flush=True)
                # ties: prefer the calmer settings (t45 / t55*), then the shorter clip (no trailing babble)
                key = (row["cer"], tag == "t70", row["secs"])
                if best is None or key < best[0]:
                    best = (key, f, row)
        _, f, row = best
        sf.write(str(a.out / f"{npc}_v22.wav"), *sf.read(str(f)))
        row["text"] = text
        print("BEST", json.dumps(row, ensure_ascii=False), flush=True)
    (a.out / "scores.jsonl").write_text("\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n",
                                        encoding="utf-8")


if __name__ == "__main__":
    main()
