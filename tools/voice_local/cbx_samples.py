r"""V19 voice trial: Chatterbox Multilingual (Resemble AI, MIT) cloning each character's own greeting voice.

  D:\\zaman-tts\\cbx\\Scripts\\python.exe tools/voice_local/cbx_samples.py <out_dir>

Reference = game/assets/audio/voice/npc/<npc>_g1.ogg (the character's existing greeting), so every character keeps
its own voice. Lines are real offline-bank / case lines. Samples only; nothing is wired into the game.
"""
import sys
import time
from pathlib import Path

import soundfile as sf
import torch

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")
LINES = [
    ("oba", "أنا أوبا. رمحي ما يخيبش. اسأل عن الصيد، مش عن الليل يا غريب."),
    ("neferet", "ماعت شاهدة عليّا، أنا كنت في المعبد وقت الغروب."),
    ("umm_hamdan", "أهلاً يا ضنايا. أنا أم حمدان، وده بيت جدّي، وقف أصيل من أيام الخليفة."),
    ("tariq", "البضاعة بضاعتي والختم ختمي، ومن عنده بيّنة فليأتِ بها إلى القاضي."),
]


def main() -> None:
    from chatterbox.mtl_tts import ChatterboxMultilingualTTS

    # device_count, not is_available: with CUDA_VISIBLE_DEVICES="" is_available() still says True on Windows
    dev = "cuda" if torch.cuda.device_count() > 0 else "cpu"
    model = ChatterboxMultilingualTTS.from_pretrained(device=dev)
    for npc, text in LINES:
        ref_ogg = ROOT / f"game/assets/audio/voice/npc/{npc}_g1.ogg"
        ref = OUT / f"_ref_{npc}.wav"
        a, sr = sf.read(str(ref_ogg))
        sf.write(str(ref), a, sr)
        t0 = time.time()
        wav = model.generate(text, language_id="ar", audio_prompt_path=str(ref))
        sf.write(str(OUT / f"cbx_{npc}.wav"), wav.squeeze(0).cpu().numpy(), model.sr)
        ref.unlink()
        print(f"cbx_{npc}.wav {time.time() - t0:.1f}s on {dev}", flush=True)


if __name__ == "__main__":
    main()
