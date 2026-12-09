"""Cut the video from video/shotlist.yaml with ffmpeg: every shot becomes a 1920x1080 30 fps segment (stills are
held for `dur`, clips trimmed to in/out), an optional Arabic caption is laid on as a lower third, then all
segments are joined and an optional voice-over is mixed in. Output: video/out/zaman_video.mp4 (must be <= 5:00).

Missing raw clips are replaced by a labelled placeholder so the timing can be checked before recording.
ffmpeg: $FFMPEG, else the one on PATH, else the imageio-ffmpeg binary.
  python tools/video/edit.py [--shotlist video/shotlist.yaml]
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "video" / "out"
SEG = OUT / "_segments"
MAX_SECS = 300.0


def ffmpeg_exe() -> str:
    exe = os.environ.get("FFMPEG") or shutil.which("ffmpeg")
    if not exe:
        import imageio_ffmpeg
        exe = imageio_ffmpeg.get_ffmpeg_exe()
    return exe


def caption_png(text: str, path: Path) -> None:
    """Arabic needs a real shaper: render the lower third in Chrome (same approach as make_cards.py)."""
    from playwright.sync_api import sync_playwright
    fonts = (ROOT / "game/assets/fonts").as_uri()
    html = path.with_suffix(".html")
    html.write_text(f"""<html><head><meta charset=utf-8><style>
@font-face {{ font-family: Cairo; src: url('{fonts}/Cairo.ttf'); }}
html,body {{ margin:0; width:1920px; height:1080px; background:transparent; }}
div {{ position:absolute; bottom:70px; right:90px; padding:14px 34px; font:600 46px Cairo; color:#f0e6d2;
      background:rgba(23,18,13,.82); border-right:8px solid #d6a84a; border-radius:8px; direction:rtl; }}
</style></head><body><div>{text}</div></body></html>""", encoding="utf-8")
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome")
        pg = b.new_page(viewport={"width": 1920, "height": 1080})
        pg.goto(html.as_uri())
        pg.evaluate("document.fonts.ready")
        pg.wait_for_timeout(200)
        pg.screenshot(path=str(path), omit_background=True)
        b.close()
    html.unlink()


def run(cmd: list[str]) -> None:
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode:
        sys.exit("ffmpeg failed:\n" + r.stderr[-1500:])


def segment(ff: str, i: int, shot: dict) -> tuple[Path, float]:
    src = ROOT / shot["file"]
    out = SEG / f"{i:02d}_{shot['id']}.mp4"
    fit = "scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:color=0x17120d,fps=30,format=yuv420p"
    silent = ["-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo"]
    if src.suffix.lower() in (".png", ".jpg", ".jpeg"):
        dur = float(shot.get("dur", 4))
        inputs = ["-loop", "1", "-t", str(dur), "-i", str(src)] + silent
        amap = "1:a"
    elif src.exists():
        a, b = float(shot.get("in", 0)), float(shot.get("out", 0)) or None
        dur = (b - a) if b else float(shot.get("dur", 10))
        inputs = ["-ss", str(a), "-t", str(dur), "-i", str(src)] + silent
        amap = "[a]"
    else:  # placeholder with the shot id, so the cut can be timed before recording
        dur = float(shot.get("out", 0)) - float(shot.get("in", 0)) or float(shot.get("dur", 5))
        inputs = ["-f", "lavfi", "-t", str(dur), "-i", "color=c=0x2a2016:s=1920x1080:r=30"] + silent
        amap = "1:a"
        print(f"  placeholder for missing {shot['file']}")
    vf = f"[0:v]{fit}[v0]"
    extra: list[str] = []
    last = "[v0]"
    if shot.get("caption"):
        cap = SEG / f"{i:02d}_cap.png"
        caption_png(shot["caption"], cap)
        extra = ["-i", str(cap)]
        vf += ";[v0][2:v]overlay=0:0[v1]"
        last = "[v1]"
    if amap == "[a]":
        vf += ";[0:a][1:a]amix=inputs=2:duration=first,aresample=48000[a]"
    cmd = [ff, "-y", *inputs, *extra, "-filter_complex", vf, "-map", last, "-map", amap,
           "-t", str(dur), "-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-c:a", "aac", "-b:a", "160k",
           "-ar", "48000", "-ac", "2", str(out)]
    run(cmd)
    return out, dur


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--shotlist", default=str(ROOT / "video" / "shotlist.yaml"))
    args = ap.parse_args()
    cfg = yaml.safe_load(Path(args.shotlist).read_text(encoding="utf-8"))
    ff = ffmpeg_exe()
    shutil.rmtree(SEG, ignore_errors=True)
    SEG.mkdir(parents=True)
    segs, total = [], 0.0
    for i, shot in enumerate(cfg["shots"]):
        p, d = segment(ff, i, shot)
        segs.append(p)
        total += d
        print(f"{i:02d} {shot['id']:<10} {d:5.1f}s  total {total:6.1f}s  ({shot.get('award', '')})")
    if total > MAX_SECS:
        sys.exit(f"too long: {total:.1f}s > {MAX_SECS:.0f}s, shorten the shot list")
    lst = SEG / "list.txt"
    lst.write_text("".join(f"file '{p.as_posix()}'\n" for p in segs), encoding="utf-8")
    joined = SEG / "joined.mp4"
    run([ff, "-y", "-f", "concat", "-safe", "0", "-i", str(lst), "-c", "copy", str(joined)])
    final = OUT / "zaman_video.mp4"
    vo = cfg.get("voiceover")
    if vo:
        lvl = float(cfg.get("music_level", 0.35))
        run([ff, "-y", "-i", str(joined), "-i", str(ROOT / vo), "-filter_complex",
             f"[0:a]volume={lvl}[g];[g][1:a]amix=inputs=2:duration=first:normalize=0[a]",
             "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", str(final)])
    else:
        shutil.copy(joined, final)
    print(f"wrote {final} ({total:.1f}s)")


if __name__ == "__main__":
    main()
