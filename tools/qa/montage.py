"""Side-by-side montage (baseline | now) for each hero view, for V14.6 scoring.

Usage: python tools/qa/montage.py [--now docs/screens/v12/montage/now]
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
V12 = ROOT / "docs" / "screens" / "v12"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--now", default=str(V12 / "montage" / "now"))
    ap.add_argument("--out", default=str(V12 / "montage"))
    ap.add_argument("--base", default=str(V12 / "baseline"), help="baseline PNGs (V13: docs/screens/v13/before)")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    font = ImageFont.load_default(size=28)
    for now in sorted(Path(args.now).glob("*.png")):
        base = Path(args.base) / now.name
        if not base.exists():
            continue
        sheet = Image.new("RGB", (1928, 584), "black")
        draw = ImageDraw.Draw(sheet)
        for x, label, path in ((0, "BASELINE", base), (968, "NOW", now)):
            sheet.paste(Image.open(path).convert("RGB").resize((960, 540)), (x, 44))
            draw.text((x + 8, 6), f"{label}  {now.stem}", fill="white", font=font)
        sheet.save(out / f"{now.stem}.jpg", quality=90)
        print(out / f"{now.stem}.jpg")


if __name__ == "__main__":
    main()
