"""V14.6: near-black beards read as flat slabs; lift them to a dark brown so the strands show.

Run after every character build (plain Python, safe to run twice):  python tools/blender/retone_beard.py
"""
import json
from pathlib import Path

CAST = Path(__file__).resolve().parents[2] / "game" / "assets" / "3d" / "characters" / "cast"
FLOOR = [0.22, 0.135, 0.08]  # linear RGB: the darkest a beard may be


def main() -> None:
    for path in sorted(CAST.glob("*.gltf")):
        doc = json.loads(path.read_text(encoding="utf-8"))
        changed = False
        for mat in doc["materials"]:
            if not mat["name"].endswith("_beard"):
                continue
            fac = mat["pbrMetallicRoughness"]["baseColorFactor"]
            if fac[0] < FLOOR[0] - 1e-6:
                mat["pbrMetallicRoughness"]["baseColorFactor"] = FLOOR + fac[3:]
                changed = True
        if changed:
            path.write_text(json.dumps(doc, separators=(",", ":")), encoding="utf-8", newline="")
            print(path.stem)


if __name__ == "__main__":
    main()
