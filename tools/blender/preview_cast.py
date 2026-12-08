"""Quick look at built cast members: full body front, 3/4, and a head-and-shoulders bust, tiled in one PNG.

  blender -b --factory-startup -P tools/blender/preview_cast.py -- <out_dir> id [id ...]
Renders with EEVEE (falls back to Workbench textured) so materials/tints read like the game.
"""
import json, math, os, sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CAST = os.path.join(ROOT, "game", "assets", "3d", "characters", "cast")
argv = sys.argv[sys.argv.index("--") + 1:]
OUT, IDS = os.path.abspath(argv[0]), argv[1:]
os.makedirs(OUT, exist_ok=True)


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 480, 720
    sc.render.film_transparent = False
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.52, 0.48, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "SUN"))
    fill.data.energy = 1.2
    fill.rotation_euler = (math.radians(70), 0, math.radians(150))
    sc.collection.objects.link(fill)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def look(cam, eye, target, lens):
    cam.location = eye
    cam.data.lens = lens
    d = (target - eye).normalized()
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def main():
    for cid in IDS:
        sc, cam = setup()
        bpy.ops.import_scene.gltf(filepath=os.path.join(CAST, cid + ".gltf"))
        # stop on the first frame of the idle clip if there is one
        for ob in sc.objects:
            if ob.type == "ARMATURE" and ob.animation_data:
                for t in ob.animation_data.nla_tracks:
                    t.mute = "Idle" != t.name
        sc.frame_set(10)
        rep = json.load(open(os.path.join(CAST, "cast_report.json"))).get(cid, {})
        h = rep.get("height_m", 1.7)
        eye = rep.get("eye_m", h - 0.1)
        shots = [("front", Vector((0, -4.2, h * 0.55)), Vector((0, 0, h * 0.5)), 50),
                 ("threeq", Vector((2.6, -3.2, h * 0.75)), Vector((0, 0, h * 0.5)), 50),
                 ("bust", Vector((0.35, -1.25, eye + 0.02)), Vector((0, 0, eye - 0.1)), 60)]
        paths = []
        for name, e, t, lens in shots:
            look(cam, e, t, lens)
            p = os.path.join(OUT, "%s_%s.png" % (cid, name))
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            paths.append(p)
        print("PREVIEW", cid, " ".join(paths))


main()
