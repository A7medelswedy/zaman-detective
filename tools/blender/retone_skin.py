"""Set each character's skin tint from the REAL median colour of its skin texture.

make_characters.py estimates the texture colour from a hand-written table, which left skins far
paler than the tone in cast_spec.py. Run this after every character build (plain Python, no Blender):
    python tools/blender/retone_skin.py
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from cast_spec import CAST  # noqa: E402

OUT = HERE.parents[1] / "game" / "assets" / "3d" / "characters" / "cast"
# The warm key lights blow skin out: darken and warm the linear target (judged in capture_views.ps1).
EXPOSURE = np.array([0.76, 0.66, 0.56])


def lin(c: np.ndarray) -> np.ndarray:
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def median_linear(path: Path) -> np.ndarray:
    px = np.asarray(Image.open(path).convert("RGB").resize((256, 256)), dtype=float).reshape(-1, 3) / 255
    px = px[px.sum(axis=1) > 0.3]  # skip the black background of the UV atlas
    return lin(np.median(px, axis=0))


def factor(tone: str, texture: np.ndarray) -> list[float]:
    target = lin(np.array([int(tone[i:i + 2], 16) / 255 for i in (1, 3, 5)])) * EXPOSURE
    return [round(float(v), 4) for v in np.clip(target / np.maximum(texture, 1e-3), 0.0, 1.0)]


def main() -> None:
    for cid, spec in CAST.items():
        path = OUT / f"{cid}.gltf"
        if not path.exists():
            continue
        skin, tone = spec["skin"]
        fac = factor(tone, median_linear(OUT / "tex" / f"skin_{skin}.jpg"))
        doc = json.loads(path.read_text(encoding="utf-8"))
        for mat in doc["materials"]:
            if mat["name"] == f"{cid}_skin":
                mat["pbrMetallicRoughness"]["baseColorFactor"] = fac + [1.0]
                print(cid, tone, fac)
        path.write_text(json.dumps(doc, separators=(",", ":")), encoding="utf-8", newline="")


if __name__ == "__main__":
    main()
