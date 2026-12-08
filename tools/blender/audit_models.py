"""V12.2 model audit: triangles, materials and textures of every 3D model file.

Run headless (Blender 4.x):
    blender -b --factory-startup -P tools/blender/audit_models.py -- game/assets docs/model_audit.json

For every .glb/.gltf/.fbx under the root it imports the file into an empty scene and
records: triangle count (evaluated, after modifiers), mesh objects, skinned or not,
unique materials, duplicate material groups (same base colour texture + factors), and every
image with its pixel size. Writes JSON; tools/qa/model_audit_report.py turns it into
docs/MODEL_AUDIT.md. Read-only: it never writes model files.
"""
import json
import os
import sys
import time

import bpy  # type: ignore

EXTS = (".glb", ".gltf", ".fbx")


def _args():
    argv = sys.argv
    argv = argv[argv.index("--") + 1:] if "--" in argv else []
    root = argv[0] if argv else "game/assets"
    out = argv[1] if len(argv) > 1 else "docs/model_audit.json"
    only = argv[2] if len(argv) > 2 else ""
    return root, out, only


def _reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _import(path):
    low = path.lower()
    if low.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)


def _mat_signature(mat):
    """Signature used to find duplicate materials (same look, different datablock)."""
    if mat is None or not mat.use_nodes:
        return ("flat", tuple(round(c, 3) for c in (mat.diffuse_color if mat else (1, 1, 1, 1))))
    parts = []
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image is not None:
            parts.append(("img", node.image.filepath or node.image.name.split(".")[0]))
        elif node.type == "BSDF_PRINCIPLED":
            bc = node.inputs["Base Color"].default_value
            parts.append(("bc", tuple(round(c, 3) for c in bc)))
            parts.append(("r", round(node.inputs["Roughness"].default_value, 3)))
            parts.append(("m", round(node.inputs["Metallic"].default_value, 3)))
    return tuple(sorted(parts))


def audit_file(path):
    _reset()
    t0 = time.time()
    _import(path)
    dg = bpy.context.evaluated_depsgraph_get()
    tris = 0
    meshes = 0
    skinned = False
    shape_keys = False
    mats = {}
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        meshes += 1
        if any(m.type == "ARMATURE" for m in obj.modifiers) or (obj.parent and obj.parent.type == "ARMATURE"):
            skinned = True
        if obj.data.shape_keys is not None:
            shape_keys = True
        ev = obj.evaluated_get(dg)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        ev.to_mesh_clear()
        for slot in obj.material_slots:
            if slot.material is not None:
                mats[slot.material.name] = slot.material
    sigs = {}
    for name, mat in mats.items():
        sigs.setdefault(_mat_signature(mat), []).append(name)
    dup_groups = [v for v in sigs.values() if len(v) > 1]
    images = []
    for img in bpy.data.images:
        if img.size[0] == 0:
            continue
        images.append({"name": img.name, "w": int(img.size[0]), "h": int(img.size[1]),
                       "packed": img.packed_file is not None})
    anims = len(bpy.data.actions)
    return {
        "tris": tris, "meshes": meshes, "skinned": skinned, "shape_keys": shape_keys,
        "materials": len(mats), "duplicate_material_groups": dup_groups,
        "images": images, "actions": anims, "seconds": round(time.time() - t0, 2),
    }


def main():
    root, out, only = _args()
    files = []
    for dp, _dn, fn in os.walk(root):
        for f in fn:
            if f.lower().endswith(EXTS) and (not only or only in dp.replace("\\", "/") + "/" + f):
                files.append(os.path.join(dp, f).replace("\\", "/"))
    files.sort()
    result = {}
    for i, path in enumerate(files):
        try:
            result[path] = audit_file(path)
        except Exception as exc:  # keep going; record the failure
            result[path] = {"error": str(exc)[:200]}
        print("[audit] %d/%d %s %s" % (i + 1, len(files), path, result[path].get("tris", "ERR")), flush=True)
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(result, fh, indent=1)
    print("[audit] wrote %s (%d files)" % (out, len(result)), flush=True)


main()
