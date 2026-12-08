"""Asset pipeline for Zaman Detective v2 (CC0 / own / AI-generated only).

Commands:
  validate                    check palettes.json (16-24 valid hex colors per era)
  fetch <era-pack-name>       download a CC0 pack listed in PACKS into tools/assets/_raw/<name>/
  quantize <era> <in> <out>   remap a PNG to the era palette (nearest color, keeps alpha)

Downloaded archives are untrusted: they are extracted into their own empty dir only.
Every pack used must be recorded in docs/ASSETS.md and docs/CREDITS.md.
"""
import io
import json
import re
import sys
import urllib.request
import zipfile
from pathlib import Path

HERE = Path(__file__).parent
PALETTES = json.loads((HERE / "palettes.json").read_text(encoding="utf-8"))
HEX = re.compile(r"^#[0-9a-fA-F]{6}$")

# name -> (page url, direct zip url or "", license). Direct zip URLs are NOT filled in:
# kenney.nl returned 403 to scripted requests during V1.1. Open the page in a browser,
# copy the Download link here (or drop the zip into _raw/<name>/ manually), confirm CC0.
PACKS = {
    "kenney-isometric-miniature-dungeon": ("https://kenney.nl/assets/isometric-miniature-dungeon", "", "CC0"),
    "kenney-isometric-miniature-library": ("https://kenney.nl/assets/isometric-miniature-library", "", "CC0"),
}


def validate() -> int:
    bad = 0
    for era, cols in PALETTES.items():
        ok = 16 <= len(cols) <= 24 and all(HEX.match(c) for c in cols) and len(set(cols)) == len(cols)
        print(f"{era}: {len(cols)} colors {'OK' if ok else 'BAD'}")
        bad += 0 if ok else 1
    return bad


def fetch(name: str) -> None:
    page, url, lic = PACKS[name]
    if not url:
        raise SystemExit(f"no direct zip URL set for {name}; get it from {page}")
    out = HERE / "_raw" / name
    out.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    data = urllib.request.urlopen(req, timeout=60).read()
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        for m in z.namelist():  # zip-slip guard
            if m.startswith("/") or ".." in Path(m).parts:
                raise SystemExit(f"unsafe path in zip: {m}")
        z.extractall(out)
    print(f"{name} ({lic}) -> {out}")


def quantize(era: str, src: str, dst: str) -> None:
    from PIL import Image  # pip install pillow

    pal = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in PALETTES[era]]
    im = Image.open(src).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            best = min(pal, key=lambda p: (p[0] - r) ** 2 + (p[1] - g) ** 2 + (p[2] - b) ** 2)
            px[x, y] = (*best, a)
    im.save(dst)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "validate"
    if cmd == "validate":
        sys.exit(validate())
    elif cmd == "fetch":
        fetch(sys.argv[2])
    elif cmd == "quantize":
        quantize(*sys.argv[2:5])
    else:
        raise SystemExit(__doc__)
