"""V24: record the gameplay clips of the video from the real 3D game, no human at the keyboard.

Godot's Movie Maker writes every frame (fixed 30 fps, with the game's sound) while the demo director
(game/scripts/world/demo_director.gd) plays like a person: walks, talks to characters through the real dialogue
panel, examines the forger's trace and opens the court from the judge. NPC replies come from the live AI service
(ZAMAN_BACKEND, default our Vercel URL) so the footage shows real model output, checked by the real guards.

  python tools/video/record.py [clip ...]        clips: stone_age pharaonic fatimid   (default: all)
Output: video/raw/<NN>_<clip>.mp4 (names match video/shotlist.yaml).
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import imageio_ffmpeg

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT") or str(Path.home() / "bin" / "Godot_v4.7.2-stable_win64.exe")
BACKEND = os.environ.get("ZAMAN_BACKEND", "https://vercel-omega-steel-64.vercel.app")
CLIPS = {
    "stone_age": ("02_stone_age", "prehistoric", "o_forger_sand,oba,tita,court:kabo",
                  "oba=إنت كنت فين الفجر يا أوبا؟|حد قرّب من حجر النار وإنت هنا؟;"
                  "tita=إنتي كنتي فين الفجر؟|إيه السواد اللي على إيدك ده؟", 95),
    "pharaonic": ("03_pharaonic", "pharaonic", "o_forger_papyrus,senenmut,neferet,court:khenti",
                  "senenmut=البردية اختفت إمتى بالظبط؟|مين كان معاك في المخزن؟;"
                  "neferet=إنتي كنتي فين ليلة السرقة؟|مين عنده مفتاح المعبد؟", 95),
    "fatimid": ("04_fatimid", "fatimid", "o_forger_seal,umm_hamdan,ayyub,court:qadi_ibrahim",
                "umm_hamdan=إيه حكاية صك الوقف ده؟|مين اللي قالك إن الصك اتغيّر؟;"
                "ayyub=إنت اللي كتبت الصك ده؟|الحبر ده جديد ولا قديم؟", 95),
}


def record(key: str) -> Path:
    name, era, demo, questions, secs = CLIPS[key]
    tmp = Path(tempfile.mkdtemp(prefix="zaman_rec_"))
    (tmp / "appdata").mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith("ZAMAN_")}
    env.update({"ZAMAN_DEBUG_ERA": era, "ZAMAN_NO_TOUR": "1", "ZAMAN_BACKEND": BACKEND, "ZAMAN_DEMO": demo,
                "ZAMAN_DEMO_Q": questions, "APPDATA": str(tmp / "appdata")})
    avi = tmp / "clip.avi"
    cmd = [GODOT, "--path", str(ROOT / "game"), f"res://scenes/eras/{era}.tscn", "--resolution", "1280x720",
           "--write-movie", str(avi), "--fixed-fps", "30", "--quit-after", str(secs * 30)]
    print("recording", key, flush=True)
    subprocess.run(cmd, env=env, timeout=1800, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    out = ROOT / "video" / "raw" / f"{name}.mp4"
    out.parent.mkdir(parents=True, exist_ok=True)
    ff = imageio_ffmpeg.get_ffmpeg_exe()
    subprocess.run([ff, "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-pix_fmt", "yuv420p",
                    "-crf", "20", "-c:a", "aac", "-b:a", "160k", str(out)], check=True)
    shutil.rmtree(tmp, ignore_errors=True)
    print("wrote", out, flush=True)
    return out


if __name__ == "__main__":
    for k in sys.argv[1:] or list(CLIPS):
        record(k)
