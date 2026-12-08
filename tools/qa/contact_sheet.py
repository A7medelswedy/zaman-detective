"""Tile screenshots into one image for review.
Usage: python tools/qa/contact_sheet.py <dir> <out.jpg> <number> [<number> ...]  (numbers = the NNN_ file prefixes)"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

src, out, nums = Path(sys.argv[1]), sys.argv[2], [int(n) for n in sys.argv[3:]]
W, H, COLS = 640, 360, 3
sheet = Image.new("RGB", (W * COLS, H * ((len(nums) + COLS - 1) // COLS)), "black")
for i, n in enumerate(nums):
    found = sorted(src.glob(f"{n:03d}_*.jpg"))
    if not found:
        continue
    x, y = (i % COLS) * W, (i // COLS) * H
    sheet.paste(Image.open(found[0]).resize((W, H), Image.LANCZOS), (x, y))
    draw = ImageDraw.Draw(sheet)
    draw.rectangle([x, y + H - 14, x + 260, y + H], fill="black")
    draw.text((x + 3, y + H - 13), found[0].stem, fill="yellow")
sheet.save(out, quality=82)
