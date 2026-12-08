"""Tile preview_cast.py renders into one small sheet for review.
Usage: python tools/qa/cast_sheet.py <preview_dir> <out.jpg> <views comma list> id [id ...]
e.g.   python tools/qa/cast_sheet.py .dl_v125/preview .dl_v125/preview/sheet.jpg threeq,bust tariq qadi_ibrahim"""
import sys
from pathlib import Path

from PIL import Image

src, out, views, ids = Path(sys.argv[1]), sys.argv[2], sys.argv[3].split(","), sys.argv[4:]
W, H = 480, 720
sheet = Image.new("RGB", (W * len(views) * len(ids), H), "black")
for j, cid in enumerate(ids):
    for i, v in enumerate(views):
        p = src / f"{cid}_{v}.png"
        if p.exists():
            sheet.paste(Image.open(p).convert("RGB"), ((j * len(views) + i) * W, 0))
scale = min(1.0, 1600 / sheet.width)
sheet.resize((int(sheet.width * scale), int(H * scale))).save(out, quality=88)
print("sheet", out, sheet.size)
