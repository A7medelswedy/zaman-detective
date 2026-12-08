"""V12.2: reduce triangles of heavy props WITHOUT touching textures.

    blender -b --factory-startup -P tools/blender/decimate_models.py -- docs/model_audit_before.json [--dry] [--only substr]

Picks every file from the audit JSON that is over the limit (props 15k tris, characters 40k tris;
characters with skins or shape keys are skipped and reported, none are over the limit today), then:
  1. merges duplicate materials (same images, colour, roughness, metallic, blend mode),
  2. Decimate PLANAR (0.5 deg, delimit UV/material/seam/sharp: flat areas only, UVs kept),
  3. Decimate COLLAPSE down to the target (UVs interpolated, triangulated),
  4. clears custom split normals and re-smooths by angle (40 deg, sharp edges kept),
  5. exports back to the SAME path and format. .gltf files keep pointing at their ORIGINAL texture
     files (export_keep_originals), .glb files re-embed the same images unchanged in size.
Targets: props 15k; buildings (path has /buildings/) max(15k, 50% of the original) so large
silhouettes keep their shape. The original files stay in git history (revert with git checkout).
"""
import json
import math
import os
import sys

import bpy  # type: ignore

PROP_LIMIT = 15000
CHAR_LIMIT = 40000


def _args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    audit = argv[0] if argv else "docs/model_audit_before.json"
    dry = "--dry" in argv
    only = ""
    if "--only" in argv:
        only = argv[argv.index("--only") + 1]
    return audit, dry, only


def is_character(path, rec):
    p = path.lower()
    return "/characters/" in p or "/anims/" in p or (rec.get("skinned") and "/animals/" not in p)


def target_for(path, rec):
    if is_character(path, rec):
        return CHAR_LIMIT
    if "/buildings/" in path.lower():
        return max(PROP_LIMIT, int(rec["tris"] * 0.5))
    return PROP_LIMIT


def mat_sig(mat):
    parts = [("blend", getattr(mat, "blend_method", "")), ("nodes", len(mat.node_tree.nodes) if mat.use_nodes else 0)]
    if not mat.use_nodes:
        parts.append(("dc", tuple(round(c, 4) for c in mat.diffuse_color)))
        return tuple(parts)
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE":
            parts.append(("img", node.image.name if node.image else ""))
        elif node.type == "BSDF_PRINCIPLED":
            for key in ("Base Color", "Roughness", "Metallic", "Alpha"):
                v = node.inputs[key].default_value
                v = tuple(round(c, 4) for c in v) if hasattr(v, "__len__") else round(v, 4)
                parts.append((key, v))
    return tuple(sorted(parts, key=str))


def merge_duplicate_materials(objs):
    seen = {}
    merged = 0
    for obj in objs:
        for slot in obj.material_slots:
            m = slot.material
            if m is None:
                continue
            sig = mat_sig(m)
            keep = seen.setdefault(sig, m)
            if keep is not m:
                slot.material = keep
                merged += 1
    return merged


def tri_count(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    n = 0
    for obj in objs:
        me = obj.evaluated_get(dg).to_mesh()
        me.calc_loop_triangles()
        n += len(me.loop_triangles)
        obj.evaluated_get(dg).to_mesh_clear()
    return n


def apply_mod(obj, mod):
    with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def process(path, rec, dry):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    is_glb = path.lower().endswith(".glb")
    bpy.ops.import_scene.gltf(filepath=path)
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if any(o.data.shape_keys for o in objs) or any(m.type == "ARMATURE" for o in objs for m in o.modifiers):
        return {"skipped": "skinned or shape keys"}
    # Instanced meshes (shared data) would be decimated once per user: make them single-user first.
    for o in objs:
        if o.data.users > 1:
            o.data = o.data.copy()
    before = tri_count(objs)
    target = target_for(path, rec)
    merged = merge_duplicate_materials(objs)
    for o in objs:
        m = o.modifiers.new("planar", "DECIMATE")
        m.decimate_type = "DISSOLVE"
        m.angle_limit = math.radians(0.5)
        m.delimit = {"UV", "MATERIAL", "SEAM", "SHARP"}
        apply_mod(o, m)
    mid = tri_count(objs)
    cur = mid
    for _ in range(3):  # collapse can stop short (seams, borders); retry on what is left
        ratio = min(1.0, target / float(max(cur, 1)))
        if ratio > 0.95:
            break
        for o in objs:
            m = o.modifiers.new("collapse", "DECIMATE")
            m.decimate_type = "COLLAPSE"
            m.ratio = ratio
            m.use_collapse_triangulate = True
            apply_mod(o, m)
        new = tri_count(objs)
        if new >= cur * 0.98:
            break
        cur = new
    for o in objs:
        if o.data.has_custom_normals:
            with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o], selected_editable_objects=[o]):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        o.data.shade_smooth()
        o.data.set_sharp_from_angle(angle=math.radians(40))
    after = tri_count(objs)
    if not dry:
        kw = dict(filepath=path, export_format="GLB" if is_glb else "GLTF_SEPARATE",
                  export_apply=True, export_yup=True, export_texcoords=True, export_normals=True,
                  export_tangents=False, export_materials="EXPORT", export_image_format="AUTO",
                  export_extras=True, export_cameras=False, export_lights=False)
        if not is_glb:
            kw["export_keep_originals"] = True
        bpy.ops.export_scene.gltf(**kw)
    return {"before": before, "planar": mid, "after": after, "target": target, "merged_materials": merged}


def main():
    audit, dry, only = _args()
    with open(audit, encoding="utf-8") as fh:
        data = json.load(fh)
    todo = []
    for path, rec in sorted(data.items()):
        if "tris" not in rec or (only and only not in path):
            continue
        lim = CHAR_LIMIT if is_character(path, rec) else PROP_LIMIT
        if rec["tris"] > lim and not path.lower().endswith(".fbx"):
            todo.append((path, rec))
    report = {}
    for path, rec in todo:
        try:
            report[path] = process(path, rec, dry)
        except Exception as exc:
            report[path] = {"error": str(exc)[:300]}
        print("[decimate] %s %s" % (path, report[path]), flush=True)
    out = "docs/decimate_report.json"
    if not dry:
        with open(out, "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=1)
        print("[decimate] wrote", out, flush=True)


main()
