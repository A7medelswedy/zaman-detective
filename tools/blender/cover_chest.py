"""Content rule fix (V14.6): paint tita's torso with her hide garment so no bare chest can show.

Moves the torso triangles of the skin surface to the hide material, directly in the built glTF.
Safe to run twice. A full rebuild no longer needs it (cast_spec.py dropped the one-shoulder strap),
but run it anyway if the MakeHuman data is not at hand:
    python tools/blender/cover_chest.py
"""
import json
from pathlib import Path

import numpy as np

CAST = Path(__file__).resolve().parents[2] / "game" / "assets" / "3d" / "characters" / "cast"
DTYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}
# bind pose, metres, Y up: waist to just under the collarbones
LOW, HIGH = 0.78, 1.11


def read(doc: dict, blob: bytes, index: int) -> np.ndarray:
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    dtype, n = DTYPES[acc["componentType"]], WIDTH[acc["type"]]
    assert view.get("byteStride") in (None, n * np.dtype(dtype).itemsize), "interleaved buffer"
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    return np.frombuffer(blob, dtype, acc["count"] * n, start).reshape(acc["count"], n)


def main(cid: str = "tita") -> None:
    path = CAST / f"{cid}.gltf"
    doc = json.loads(path.read_text(encoding="utf-8"))
    bin_path = CAST / doc["buffers"][0]["uri"]
    blob = bytearray(bin_path.read_bytes())
    names = [m["name"] for m in doc["materials"]]
    prims = doc["meshes"][0]["primitives"]
    if any(p.get("extras", {}).get("cover") for p in prims):
        print("already covered")
        return
    skin = next(p for p in prims if names[p["material"]] == f"{cid}_skin")
    hide = next(i for i, n in enumerate(names) if n.startswith(f"{cid}_hide"))

    att = skin["attributes"]
    pos = read(doc, bytes(blob), att["POSITION"])
    joints = read(doc, bytes(blob), att["JOINTS_0"]).astype(int)
    weights = read(doc, bytes(blob), att["WEIGHTS_0"]).astype(float)
    if weights.max() > 1.5:  # normalised integer weights
        weights = weights / weights.sum(axis=1, keepdims=True)
    bones = [doc["nodes"][j]["name"] for j in doc["skins"][0]["joints"]]
    arm = np.array([b.startswith(("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")) for b in bones])
    arm_weight = (weights * arm[joints]).sum(axis=1)

    torso = (pos[:, 1] > LOW) & (pos[:, 1] < HIGH) & (arm_weight < 0.5)
    tris = read(doc, bytes(blob), skin["indices"]).reshape(-1, 3)
    covered = torso[tris].any(axis=1) & (arm_weight[tris] < 0.5).all(axis=1)

    def append(data: np.ndarray, component: int) -> int:
        while len(blob) % 4:
            blob.append(0)
        raw = data.astype(DTYPES[component]).tobytes()
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": 34963})
        blob.extend(raw)
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": component,
                                 "count": int(data.size), "type": "SCALAR"})
        return len(doc["accessors"]) - 1

    component = doc["accessors"][skin["indices"]]["componentType"]
    patch = {"attributes": dict(att), "indices": append(tris[covered].ravel(), component),
             "material": hide, "extras": {"cover": True}}
    skin["indices"] = append(tris[~covered].ravel(), component)
    prims.append(patch)

    doc["buffers"][0]["byteLength"] = len(blob)
    bin_path.write_bytes(bytes(blob))
    path.write_text(json.dumps(doc, separators=(",", ":")), encoding="utf-8", newline="")
    print(f"{cid}: covered {int(covered.sum())} of {len(tris)} skin triangles")


if __name__ == "__main__":
    main()
