"""Build the game cast from MakeHuman CC0 data (no add-on code is run, only its data files are read).

  blender -b -P tools/blender/make_characters.py -- <mh_data_dir> <system_assets_dir> [ids...]

mh_data_dir    = the data/ folder of the MPFB2 zip (base.obj, targets, game_engine rig + weights)
system_assets  = the unpacked makehuman_system_assets_cc0 pack
Output: game/assets/3d/characters/cast/<id>.gltf (+ .bin, shared tex/). Animations: the CC0 UAL clips
retargeted onto each skeleton. Costumes, headgear, fabrics are generated here (our own work).
"""
import bpy, gzip, json, math, os, random, shutil, struct, sys
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from cast_spec import CAST  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
MH, SYS = os.path.abspath(argv[0]), os.path.abspath(argv[1])
ONLY = argv[2:]
OUT = os.path.join(ROOT, "game", "assets", "3d", "characters", "cast")
TEX = os.path.join(OUT, "tex")
UAL = os.path.join(ROOT, "game", "assets", "3d", "anims", "ual1.glb")
CLIPS = {"Idle": "Idle_Loop", "Idle_Talking": "Idle_Talking_Loop", "Walk": "Walk_Loop", "Walk_Formal": "Walk_Formal_Loop",
         "Interact": "Interact", "Sitting_Idle": "Sitting_Idle_Loop", "Sitting_Talking": "Sitting_Talking_Loop",
         "Idle_Torch": "Idle_Torch_Loop", "Jog_Fwd": "Jog_Fwd_Loop", "Sprint": "Sprint_Loop", "Hit_Head": "Hit_Head"}
os.makedirs(TEX, exist_ok=True)


# ------------------------------------------------------------------ MakeHuman data
def load_obj(path):
    co, uv, faces = [], [], []
    group = ""
    for line in open(path, encoding="utf-8", errors="ignore"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            co.append((float(p[1]), float(p[2]), float(p[3])))
        elif p[0] == "vt":
            uv.append((float(p[1]), float(p[2])))
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            vs, ts = [], []
            for t in p[1:]:
                a = t.split("/")
                vs.append(int(a[0]) - 1)
                ts.append(int(a[1]) - 1 if len(a) > 1 and a[1] else 0)
            faces.append((group, vs, ts))
    return np.array(co), uv, faces


BASE_CO, BASE_UV, BASE_FACES = load_obj(os.path.join(MH, "3dobjs", "base.obj"))
GROUP_VERTS = {}
for g, vs, _ in BASE_FACES:
    GROUP_VERTS.setdefault(g, set()).update(vs)
NBODY = max(GROUP_VERTS["body"]) + 1
RIG = json.load(open(os.path.join(MH, "rigs", "standard", "rig.game_engine.json")))
RIG = RIG.get("bones", RIG)
WEIGHTS = json.load(open(os.path.join(MH, "rigs", "standard", "weights.game_engine.json")))["weights"]
VW = [dict() for _ in range(len(BASE_CO))]
for bone, lst in WEIGHTS.items():
    for vi, w in lst:
        if w > 0:
            VW[vi][bone] = w


def apply_target(co, name, w):
    if w <= 1e-4:
        return
    path = os.path.join(MH, "targets", name + ".target.gz")
    if not os.path.exists(path):
        if "universal" not in name and "/" in name:
            print("WARN missing target", name)
        return
    for line in gzip.open(path, "rt"):
        p = line.split()
        if len(p) == 4 and p[0][0] != "#":
            i = int(p[0])
            co[i, 0] += w * float(p[1])
            co[i, 1] += w * float(p[2])
            co[i, 2] += w * float(p[3])


def tri_mix(v, lo, mid, hi):
    if v < 0.5:
        return {lo: 1 - v * 2, mid: v * 2}
    return {mid: 2 - v * 2, hi: v * 2 - 1}


def shape_body(b):
    co = BASE_CO.copy()
    years = b["age"]
    if years < 25:
        t = max(0.0, min(1.0, (years - 6) / 19.0)) ** 0.8
        ages = {"child": 1 - t, "young": t}
    else:
        t = min(1.0, (years - 25) / 60.0)
        ages = {"young": 1 - t, "old": t}
    genders = {"female": 1 - b["g"], "male": b["g"]}
    races = dict(zip(("african", "caucasian", "asian"), b["race"]))
    mus = tri_mix(b["mus"], "minmuscle", "averagemuscle", "maxmuscle")
    wgt = tri_mix(b["wgt"], "minweight", "averageweight", "maxweight")
    for gn, gw in genders.items():
        for an, aw in ages.items():
            if gw * aw <= 0:
                continue
            for rn, rw in races.items():
                apply_target(co, "macrodetails/%s-%s-%s" % (rn, gn, an), gw * aw * rw)
            for mn, mw in mus.items():
                for wn, ww in wgt.items():
                    w = gw * aw * mw * ww
                    apply_target(co, "macrodetails/universal-%s-%s-%s-%s" % (gn, an, mn, wn), w)
                    h = b["hgt"] - 0.5
                    apply_target(co, "macrodetails/height/%s-%s-%s-%s-%s" % (gn, an, mn, wn, "maxheight" if h > 0 else "minheight"), w * abs(h) * 2)
                    p = b["prop"] - 0.5
                    apply_target(co, "macrodetails/proportions/%s-%s-%s-%s-%s" % (gn, an, mn, wn, "idealproportions" if p > 0 else "uncommonproportions"), w * abs(p) * 2)
    for name, w in b["face"].items():
        apply_target(co, name, w)
    return co


def to_bl(v):  # MakeHuman: decimetres, Y up, facing +Z  ->  Blender: metres, Z up, facing -Y
    return Vector((v[0] * 0.1, -v[2] * 0.1, v[1] * 0.1))


# ------------------------------------------------------------------ textures (own, procedural)
def save_img(name, rgb, alpha=None, fmt="JPEG"):
    h, w = rgb.shape[:2]
    path = os.path.join(TEX, name + (".jpg" if fmt == "JPEG" else ".png"))
    img = bpy.data.images.new(name, w, h, alpha=alpha is not None)
    a = np.ones((h, w, 4), np.float32)
    a[..., :3] = np.clip(rgb, 0, 1)
    if alpha is not None:
        a[..., 3] = alpha
    img.pixels.foreach_set(a.ravel())
    img.filepath_raw = path
    img.file_format = fmt
    img.save()
    bpy.data.images.remove(img)
    return path


def noise(n, cells, rng):
    g = rng.random((cells, cells))
    x = np.linspace(0, cells, n, endpoint=False)
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    a = g[i][:, i] * (1 - f) + g[i][:, j] * f
    b = g[j][:, i] * (1 - f) + g[j][:, j] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def normal_from(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack((-dx, -dy, np.ones_like(height)))
    n /= np.linalg.norm(n, axis=2)[..., None]
    return n * 0.5 + 0.5


FABRIC_CACHE = {}


def fabric(kind):
    """returns (albedo path, normal path, roughness, metres per tile). Neutral albedo: tinted per garment."""
    if kind in FABRIC_CACHE:
        return FABRIC_CACHE[kind]
    n = 512
    rng = np.random.default_rng(sum(map(ord, kind)))
    y, x = np.mgrid[0:n, 0:n] / n
    big, mid, fine = noise(n, 6, rng), noise(n, 32, rng), noise(n, 128, rng)
    rough, tile, strength = 0.92, 0.25, 2.0
    col = None
    if kind in ("linen", "coarse", "wool", "stripes"):
        threads = {"linen": 128, "coarse": 64, "wool": 96, "stripes": 128}[kind]
        wx = np.abs(np.sin(x * math.pi * threads))
        wy = np.abs(np.sin(y * math.pi * threads))
        check = (np.floor(x * threads) + np.floor(y * threads)) % 2
        h = np.where(check > 0, wx, wy) + noise(n, 64, rng) * 0.4
        v = 0.89 + h * 0.04 + (big - 0.5) * 0.09 + (fine - 0.5) * (0.12 if kind == "coarse" else 0.05)
        if kind == "wool":
            v += (mid - 0.5) * 0.12
        if kind == "stripes":
            s = (x * 8) % 1.0
            v = v * np.where((s < 0.16) | ((s > 0.24) & (s < 0.29)), 0.55, 1.0)
        strength = {"linen": 0.5, "coarse": 1.0, "wool": 0.8, "stripes": 0.5}[kind]
    elif kind in ("hide", "leather"):
        h = mid * 0.6 + fine * 0.4
        v = 0.80 + (big - 0.5) * 0.45 + (mid - 0.5) * 0.18 + (fine - 0.5) * 0.12
        rough = 0.78 if kind == "leather" else 0.9
        strength, tile = 2.4, 0.4
    elif kind in ("fur", "hairfab"):
        streak = np.repeat(noise(n, 128, rng)[::8], 8, axis=0)
        streak = (streak + np.roll(noise(n, 200, rng), 3, 0)) * 0.5
        h = streak
        v = 0.62 + (streak - 0.5) * 1.1 + (big - 0.5) * 0.3
        if kind == "hairfab":  # strands + braided rows
            row = np.abs(np.sin(y * math.pi * 24))
            h = np.abs(np.sin(x * math.pi * 48 + (big - 0.5) * 3)) * 0.7 + row * 0.3
            v = 0.70 + h * 0.3
            rough, tile = 0.55, 0.16
        else:
            tile = 0.3
        strength = 3.0
    elif kind == "leopard":
        h = fine
        spot = noise(n, 18, rng) * 0.75 + noise(n, 48, rng) * 0.25
        ring = ((spot > 0.60) & (spot < 0.72)).astype(float)
        core = (spot >= 0.72).astype(float)
        base = np.array([0.80, 0.62, 0.34])
        col = base * (0.9 + (fine - 0.5)[..., None] * 0.35)
        col = col * (1 - core[..., None] * 0.35) * (1 - ring[..., None] * 0.82)
        strength, tile = 1.5, 0.35
    elif kind == "usekh":  # broad collar: concentric bead rows (v runs from neck to rim)
        rows = [(0.82, 0.62, 0.20), (0.12, 0.35, 0.60), (0.75, 0.22, 0.15), (0.82, 0.62, 0.20), (0.10, 0.60, 0.55), (0.82, 0.62, 0.20)]
        k = np.minimum((y * len(rows)).astype(int), len(rows) - 1)
        col = np.array(rows)[k]
        bead = np.abs(np.sin(x * math.pi * 90)) ** 0.5
        col = col * (0.55 + 0.45 * bead)[..., None]
        h = bead
        rough, tile = 0.4, 1.0
    elif kind == "tiraz":  # embroidered inscription-like band (abstract marks, not real script)
        col = np.ones((n, n, 3)) * np.array([0.82, 0.64, 0.24])
        ink = ((np.abs(y - 0.5) < 0.30) & (noise(n, 40, rng) > 0.56)) | (np.abs(y - 0.12) < 0.04) | (np.abs(y - 0.88) < 0.04)
        col[ink] = (0.16, 0.10, 0.08)
        h = fine
        rough, tile = 0.6, 0.2
    if col is None:
        col = np.dstack((v, v, v))
    a = save_img("fab_%s" % kind, col)
    nm = save_img("fab_%s_n" % kind, normal_from(h, strength), fmt="PNG")
    FABRIC_CACHE[kind] = (a, nm, rough, tile)
    return FABRIC_CACHE[kind]


def copy_tex(src, name):
    """Copy a CC0 pack texture into tex/, flattened to <=2048; returns path."""
    ext = os.path.splitext(src)[1].lower()
    dst = os.path.join(TEX, name + ext)
    if not os.path.exists(dst):
        shutil.copyfile(src, dst)
    return dst


def skin_tex(skin):
    dst = os.path.join(TEX, "skin_%s.jpg" % skin)
    if not os.path.exists(dst):
        src = mhmat_diffuse(os.path.join(SYS, "skins", skin, skin + ".mhmat"))
        img = bpy.data.images.load(src)
        if img.size[0] > 2048:
            img.scale(2048, 2048)
        img.filepath_raw = dst
        img.file_format = "JPEG"
        img.save()
        bpy.data.images.remove(img)
    return dst


def mhmat_tex(path, key):
    for line in open(path, encoding="utf-8", errors="ignore"):
        p = line.split()
        if len(p) > 1 and p[0] == key:
            return os.path.normpath(os.path.join(os.path.dirname(path), p[1]))
    return None


def mhmat_diffuse(path):
    t = mhmat_tex(path, "diffuseTexture")
    if t is None:
        raise RuntimeError("no diffuse in " + path)
    return t


def neutral_tex(src, name, size=1024, pct=92, keep_alpha=True):
    """grey-luminance copy of a pack texture so any costume colour can be tinted on; keeps weave, folds, alpha."""
    tex = os.path.join(TEX, name + (".png" if keep_alpha else ".jpg"))
    if not os.path.exists(tex):
        img = bpy.data.images.load(src)
        if img.size[0] > size:
            img.scale(size, size)
        a = np.empty(img.size[0] * img.size[1] * 4, np.float32)
        img.pixels.foreach_get(a)
        a = a.reshape(img.size[1], img.size[0], 4)
        lum = a[..., :3].mean(axis=2)
        mask = a[..., 3] > 0.5
        ref = np.percentile(lum[mask], pct) if mask.any() else lum.max()
        lum = np.clip(lum / max(1e-3, ref), 0, 1)
        save_img(name, np.dstack((lum, lum, lum)), a[..., 3] if keep_alpha else None, "PNG" if keep_alpha else "JPEG")
        bpy.data.images.remove(img)
    return tex


COMM = os.path.join(os.path.dirname(SYS), "community")  # unpacked CC0 community packs (tools/assets/mh_packs.py)


def find_asset(name):
    """folder holding <name>.mhclo: community packs first, then the system pack."""
    for base in (COMM, SYS):
        for root, _, files in os.walk(base):
            if name + ".mhclo" in files:
                return root
    raise RuntimeError("asset %s not found under %s or %s" % (name, COMM, SYS))


def asset_mhmat(d, name):
    p = os.path.join(d, name + ".mhmat")
    if os.path.exists(p):
        return p
    for line in open(os.path.join(d, name + ".mhclo"), encoding="utf-8", errors="ignore"):
        q = line.split()
        if len(q) > 1 and q[0] == "material":
            return os.path.join(d, q[1])
    return os.path.join(d, sorted(f for f in os.listdir(d) if f.endswith(".mhmat"))[0])


# ------------------------------------------------------------------ Blender helpers
MATS = {}
TINTS = {}      # material name -> rgb factor, patched into the glTF
CUTOUT = set()  # alpha-masked materials


def srgb_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hexlin(h):
    h = h.lstrip("#")
    return [srgb_lin(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)]


def material(name, albedo=None, normal=None, rough=0.9, tint="#ffffff", cut=False, metal=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = False
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Specular IOR Level"].default_value = 0.3
    if albedo:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(albedo, check_existing=True)
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if cut:
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
            CUTOUT.add(name)
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(normal, check_existing=True)
        t.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    TINTS[name] = hexlin(tint)
    MATS[name] = m
    return m


def fab_mat(kind, col, cid):
    a, n, rough, _ = fabric(kind)
    return material("%s_%s_%s" % (cid, kind, col.lstrip("#")), a, n, rough, col)


def flat_mat(cid, col, rough=0.7, metal=0.0):
    a, n, _, _ = fabric("leather")
    return material("%s_flat_%s_%d" % (cid, col.lstrip("#"), int(metal * 10)), None if metal else a, None, rough, col, metal=metal)


def make_object(name, verts, faces, uvs, mat, weights, arm):
    """verts: list[Vector]; faces: list[list[int]]; uvs: per face list of (u,v); weights: per vertex dict."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    layer = me.uv_layers.new(name="UVMap")
    li = 0
    for fi, poly in enumerate(me.polygons):
        poly.use_smooth = True
        for k in range(poly.loop_total):
            layer.data[li].uv = uvs[fi][k] if uvs else (0, 0)
            li += 1
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    groups = {}
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        tot = sum(v for _, v in top) or 1.0
        for bone, v in top:
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([i], v / tot, "REPLACE")
    ob.parent = arm
    mod = ob.modifiers.new("arm", "ARMATURE")
    mod.object = arm
    return ob


class Char:
    def __init__(self, cid, spec):
        self.id = cid
        self.spec = spec
        self.co = shape_body(spec["body"])
        ground = np.mean([self.co[i] for i in GROUP_VERTS["joint-ground"]], axis=0)
        self.co[:, 1] -= ground[1]
        self.v = [to_bl(p) for p in self.co]
        self.covered = set()
        self.parts = []
        self.rng = random.Random(cid)
        self.build_rig()
        self.measure()

    # -------------------------------------------------- rig
    def joint(self, d):
        s = d.get("strategy")
        if s == "CUBE":
            ids = GROUP_VERTS[d["cube_name"]]
        elif s == "VERTEX":
            ids = [d["vertex_index"]]
        elif s == "MEAN":
            ids = d["vertex_indices"]
        elif s == "XYZ":
            x, y, z = d["vertex_indices"]
            return Vector((self.v[x].x, self.v[y].y, self.v[z].z))
        else:
            return Vector(d["default_position"])
        return sum((self.v[i] for i in ids), Vector()) / len(ids)

    def build_rig(self):
        arm = bpy.data.armatures.new("Armature")
        ob = bpy.data.objects.new("Armature", arm)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT")
        self.heads, self.tails = {}, {}
        for name, d in RIG.items():
            b = arm.edit_bones.new(name)
            self.heads[name] = self.joint(d["head"])
            self.tails[name] = self.joint(d["tail"])
            b.head, b.tail = self.heads[name], self.tails[name]
            if (b.tail - b.head).length < 0.005:
                b.tail = b.head + Vector((0, 0, 0.02))
            b.roll = d.get("roll", 0.0)
        for name, d in RIG.items():
            if d.get("parent"):
                arm.edit_bones[name].parent = arm.edit_bones[d["parent"]]
        bpy.ops.object.mode_set(mode="OBJECT")
        self.arm = ob

    def measure(self):
        h = self.heads
        body = self.v[:NBODY]
        self.top = max(p.z for p in body)
        self.neck_z = h["neck_01"].z
        self.head_z = h["head"].z
        self.waist_z = h["spine_01"].z + (h["spine_02"].z - h["spine_01"].z) * 0.5
        self.hip_z = h["thigh_l"].z
        self.knee_z = h["calf_l"].z
        self.chestlow_z = h["spine_03"].z - 0.01
        self.shoulder_z = h["upperarm_l"].z
        self.eye_z = float(np.mean([self.v[i].z for i in GROUP_VERTS["joint-l-eye"]]))
        hv = [p for i, p in enumerate(body) if VW[i].get("head", 0) > 0.6 and p.z > self.eye_z]
        self.head_c = Vector((0, (min(p.y for p in hv) + max(p.y for p in hv)) / 2, self.eye_z))
        self.head_rx = max(abs(p.x) for p in body if p.z > self.eye_z + 0.02)
        self.head_ry = (max(p.y for p in hv) - min(p.y for p in hv)) / 2
        # triangle soup of the torso and legs, for ray-cast cross sections
        arm_bones = ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb")
        self.is_arm = [sum(w for b, w in VW[i].items() if b.startswith(arm_bones)) > 0.45 for i in range(NBODY)]
        faces = [vs for g, vs, _ in BASE_FACES if g == "body" and not any(self.is_arm[i] for i in vs)]
        self.torso_bvh = BVHTree.FromPolygons(body, faces)
        self.body_bvh = BVHTree.FromPolygons(body, [vs for g, vs, _ in BASE_FACES if g == "body"])
        self.normals = self.vertex_normals()

    def vertex_normals(self):
        n = [Vector() for _ in range(len(self.v))]
        for g, vs, _ in BASE_FACES:
            if g != "body":
                continue
            a, b, c = self.v[vs[0]], self.v[vs[1]], self.v[vs[2]]
            fn = (c - a).cross((self.v[vs[3]] if len(vs) > 3 else a) - b)
            for i in vs:
                n[i] += fn
        for i in range(len(n)):
            if n[i].length > 0:
                n[i].normalize()
        # the OBJ winding may point inward after the axis change: orient by the top of the head
        top = max(range(NBODY), key=lambda i: self.v[i].z)
        if n[top].z < 0:
            n = [-x for x in n]
        return n

    def ring(self, z, ang, extra=0.0):
        """outermost torso/leg surface radius at height z and angle ang (0 = front)."""
        d = Vector((math.sin(ang), -math.cos(ang), 0))
        c = Vector((0, self.spine_y(z), z))
        hit = self.torso_bvh.ray_cast(c + d * 0.8, -d, 0.8)
        r = (hit[0] - c).dot(d) if hit[0] else 0.04
        return c, d, max(r, 0.03) + extra

    def spine_y(self, z):
        pts = [self.heads[b] for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01")]
        zs = [p.z for p in pts]
        return float(np.interp(z, zs, [p.y for p in pts]))

    def nearest_weights(self, p, torso_only=False):
        loc, _, fi, _ = (self.torso_bvh if torso_only else self.body_bvh).find_nearest(p)
        if loc is None:
            return {"pelvis": 1.0}
        faces = self.torso_faces if torso_only else self.body_faces
        best = min(faces[fi], key=lambda i: (self.v[i] - p).length_squared)
        return dict(VW[best]) or {"pelvis": 1.0}

    @property
    def body_faces(self):
        if not hasattr(self, "_bf"):
            self._bf = [vs for g, vs, _ in BASE_FACES if g == "body"]
        return self._bf

    @property
    def torso_faces(self):
        if not hasattr(self, "_tf"):
            self._tf = [vs for vs in self.body_faces if not any(self.is_arm[i] for i in vs)]
        return self._tf

    def add(self, name, verts, faces, uvs, mat, weights):
        ob = make_object("%s_%d" % (name, len(self.parts)), verts, faces, uvs, mat, weights, self.arm)
        self.parts.append(ob)
        return ob

    # -------------------------------------------------- garments cut from the body surface
    def shell(self, name, select, ease, mat, tile, smooth=4, hide=True, rough=0.0):
        """copy the body faces whose vertices all pass `select`, push them out, relax them."""
        faces = [(vs, ts) for g, vs, ts in BASE_FACES if g == "body" and all(select(i) for i in vs)]
        if not faces:
            return
        ids = sorted({i for vs, _ in faces for i in vs})
        idx = {i: k for k, i in enumerate(ids)}
        pos = [self.v[i] + self.normals[i] * ease for i in ids]
        nb = [set() for _ in ids]
        edge_count = {}
        for vs, _ in faces:
            for a, b in zip(vs, vs[1:] + vs[:1]):
                nb[idx[a]].add(idx[b])
                nb[idx[b]].add(idx[a])
                e = (min(a, b), max(a, b))
                edge_count[e] = edge_count.get(e, 0) + 1
        border = {idx[i] for e, n in edge_count.items() if n == 1 for i in e}
        for _ in range(smooth):  # relax anatomy away, but never let cloth sink into the skin
            new = list(pos)
            for k, i in enumerate(ids):
                if k in border or not nb[k]:
                    continue
                avg = sum((pos[j] for j in nb[k]), Vector()) / len(nb[k])
                p = pos[k].lerp(avg, 0.6)
                depth = (p - self.v[i]).dot(self.normals[i])
                if depth < ease * 0.8:
                    p += self.normals[i] * (ease * 0.8 - depth)
                new[k] = p
            pos = new
        if rough:
            pos = [p + self.normals[ids[k]] * self.rng.uniform(0, rough) for k, p in enumerate(pos)]
        uvs = []
        for vs, _ in faces:
            uvs.append([(math.atan2(self.v[i].x, -self.v[i].y) * 0.16 / tile, self.v[i].z / tile) for i in vs])
        for f in uvs:  # unwrap the seam at the back
            if max(u for u, _ in f) - min(u for u, _ in f) > 0.5 / tile * 1.0:
                f[:] = [(u + (1.005 / tile if u < 0 else 0), v) for u, v in f]
        self.add(name, pos, [[idx[i] for i in vs] for vs, _ in faces], uvs, mat, [VW[i] for i in ids])
        if hide:
            for i in ids:
                if idx[i] not in border and all(idx[j] not in border for j in [ids[k] for k in nb[idx[i]]]):
                    self.covered.add(i)

    def arm_t(self, i):
        """position along the arm: 0 shoulder, 0.5 elbow, 1 wrist."""
        p = self.v[i]
        s = "l" if p.x > 0 else "r"
        a, b, c = self.heads["upperarm_" + s], self.heads["lowerarm_" + s], self.heads["hand_" + s]
        t1 = (p - a).dot(b - a) / (b - a).length_squared
        if t1 <= 1.0:
            return t1 * 0.5
        return 0.5 + 0.5 * (p - b).dot(c - b) / (c - b).length_squared

    def is_armish(self, i):
        return sum(w for b, w in VW[i].items() if b.startswith(("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"))) > 0.3

    def torso_sel(self, bottom, neck, sleeves):
        def sel(i):
            p = self.v[i]
            w = VW[i]
            if self.is_armish(i):
                return sleeves > 0 and self.arm_t(i) <= sleeves and not any(b.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")) and v > 0.3 for b, v in w.items())
            if w.get("head", 0) > 0.2:
                return False
            # neckline: a scoop that dips at the front
            front = max(0.0, 1.0 - abs(p.x) / 0.09) * (1.0 if p.y < self.heads["neck_01"].y else 0.35)
            if p.z > self.neck_z + 0.005 - neck * front:
                return False
            return p.z >= bottom
        return sel

    def top_garment(self, g, mat, tile):
        hem = {"waist": self.waist_z - 0.07, "hip": self.hip_z - 0.04}[g["hem"]]
        sel = self.torso_sel(hem, g.get("neck", 0.05), g.get("sleeves", 0))
        if g.get("strap"):  # hide wrap hung from one shoulder
            inner = sel
            def sel(i):
                p = self.v[i]
                return inner(i) and p.z < self.chestlow_z + 0.07 + max(0.0, p.x + 0.04) * 1.4
        coated = any(x["kind"] == "coat" for x in self.spec["wear"])
        self.shell("top", sel, 0.008 if coated else g.get("ease", 0.012), mat, tile, smooth=22)
        if not g.get("strap"):  # a hanging front over the shell: modest, smooth, no anatomy
            top = self.shoulder_z - 0.085 * self.top / 1.65
            lv = self.tube_profile(top, self.waist_z - 0.05, (0.012 if coated else g.get("ease", 0.012) + 0.006), 0.0, rows=12, wrinkle=0.002)
            self.loft("bodice", lv, mat, tile, seg=64, weight=lambda p: self.nearest_weights(p, True))

    def legs_garment(self, g, mat, tile):
        low = self.knee_z * (1 - g.get("length", 0.9)) + 0.05
        def sel(i):
            return not self.is_armish(i) and low < self.v[i].z < self.waist_z
        self.shell("legs", sel, g.get("ease", 0.02), mat, tile, smooth=10)

    # -------------------------------------------------- lofted skirts, bands, coats
    def leg_weights(self, p, z_top):
        """cloth below the waist follows the pelvis, and more and more the thigh/calf on its side."""
        if p.z >= self.hip_z + 0.05:
            return self.nearest_weights(p, True)
        t = min(1.0, max(0.0, (self.hip_z + 0.05 - p.z) / 0.22))
        side = max(0.0, min(1.0, 0.5 + p.x / 0.16))
        follow = 0.88 * t
        below = min(1.0, max(0.0, (self.knee_z + 0.05 - p.z) / 0.16))
        return {"pelvis": 1 - follow,
                "thigh_l": follow * side * (1 - below), "calf_l": follow * side * below,
                "thigh_r": follow * (1 - side) * (1 - below), "calf_r": follow * (1 - side) * below}

    def loft(self, name, levels, mat, tile, seg=56, arc=(0.0, 2 * math.pi), weight=None, ragged=0.0):
        """levels: list of (z, fn(angle)->point). Open or closed arc."""
        closed = arc[1] - arc[0] >= 2 * math.pi - 1e-3
        n = seg + 1
        verts, weights, faces, uvs = [], [], [], []
        circ, acc = [], 0.0
        mid = levels[len(levels) // 2]
        prev = None
        for k in range(n):
            a = arc[0] + (arc[1] - arc[0]) * k / seg
            p = mid[1](a)
            if prev is not None:
                acc += (p - prev).length
            prev = p
            circ.append(acc)
        if closed:  # whole number of texture repeats so the seam does not show
            reps = max(1, round(acc / tile))
            circ = [c / acc * reps * tile for c in circ]
        for li, (z, fn) in enumerate(levels):
            for k in range(n):
                a = arc[0] + (arc[1] - arc[0]) * k / seg
                p = fn(a)
                if ragged and li == len(levels) - 1:
                    p = p + Vector((0, 0, self.rng.uniform(-ragged, ragged * 0.5)))
                verts.append(p)
                weights.append(weight(p) if weight else self.leg_weights(p, levels[0][0]))
        for li in range(len(levels) - 1):
            for k in range(seg):
                a, b = li * n + k, li * n + k + 1
                faces.append([a, a + n, b + n, b])
                u0, u1 = circ[k] / tile, circ[k + 1] / tile
                v0, v1 = levels[li][0] / tile, levels[li + 1][0] / tile
                uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
        return self.add(name, verts, faces, uvs, mat, weights)

    def tube_profile(self, top, bottom, ease, flare, pleats=0, rows=18, hang=True, wrinkle=0.004):
        """cross sections from `top` down to `bottom`; cloth hangs from the widest point above."""
        seg = 56
        angs = [2 * math.pi * k / seg for k in range(seg)]
        zs = [top + (bottom - top) * i / rows for i in range(rows + 1)]
        table = []
        run = [0.0] * seg
        for i, z in enumerate(zs):
            rs = [self.ring(z, a, ease)[2] for a in angs]
            for _ in range(3):  # drape: no sharp valleys around the ring
                rs = [max(rs[k], (rs[k - 1] + rs[(k + 1) % seg]) / 2) for k in range(seg)]
            if hang:
                run = [max(run[k] - 0.004, rs[k]) for k in range(seg)]
                rs = list(run)
            t = i / rows
            row = []
            for k, a in enumerate(angs):
                r = rs[k] + flare * t
                if pleats:
                    r += 0.007 * min(1.0, t * 3) * (abs(math.sin(a * pleats / 2)) - 0.5)
                r += wrinkle * t * math.sin(a * 7 + 1.3) * math.sin(t * 5 + a * 3)
                row.append(r)
            table.append(row)

        def level(i):
            z = zs[i]
            def fn(a):
                x = (a / (2 * math.pi) * seg) % seg
                k = int(x)
                f = x - k
                r = table[i][k] * (1 - f) + table[i][(k + 1) % seg] * f
                return Vector((math.sin(a) * r, self.spine_y(z) - math.cos(a) * r, z))
            return (z, fn)
        return [level(i) for i in range(rows + 1)]

    def z_of(self, key):
        if isinstance(key, str):
            return {"waist": self.waist_z, "chestlow": self.chestlow_z, "hip": self.hip_z}[key]
        return key

    def hem_z(self, frac):  # "bottom" is a fraction of body height
        return frac * self.top

    def skirt(self, g, mat, tile):
        top = self.z_of(g.get("top", "waist")) + 0.015
        bottom = self.hem_z(g["bottom"])
        lv = self.tube_profile(top, bottom, 0.018, g.get("flare", 0.04), g.get("pleats", 0))
        self.loft("skirt", lv, mat, tile, seg=112 if g.get("pleats", 0) > 20 else 64, ragged=g.get("ragged", 0))
        self.skirt_bottom = min(getattr(self, "skirt_bottom", 9), bottom)
        for i in range(NBODY):
            if not self.is_armish(i) and max(bottom + 0.12, self.knee_z + 0.02) < self.v[i].z < top - 0.04:
                self.covered.add(i)

    def band(self, name, z, width, ease, mat, tile, wf=None, tilt=0.0):
        def lv(zz):
            def fn(a):
                dz = tilt * math.cos(a)
                c, d, r = self.ring(zz + dz, a, ease)
                return c + d * r
            return (zz, fn)
        self.loft(name, [lv(z + width / 2), lv(z), lv(z - width / 2)], mat, tile, weight=wf or (lambda p: self.nearest_weights(p, True)))

    def belt(self, g, mat, tile):
        w = g.get("width", 0.05)
        z = self.waist_z
        outer = 0.036 + (0.016 if any(x["kind"] == "coat" for x in self.spec["wear"]) else 0)
        self.band("belt", z, w, outer, mat, tile, tilt=0.012)
        # knot and two hanging ends
        c, d, r = self.ring(z, 0.28, outer + 0.012)
        for k, (dx, ln) in enumerate(((0.0, 0.20), (0.03, 0.15))):
            self.panel("beltend", [(z - ln * t, 0.28 + dx * 2 - 0.09, 0.28 + dx * 2 + 0.09, outer + 0.012 + 0.012 * k + t * 0.02) for t in (0, 0.5, 1)], mat, tile, seg=3)

    def panel(self, name, rows, mat, tile, seg=8, weight=None):
        """rows: (z, angle_from, angle_to, ease) hugging the body: aprons, tails, front pieces."""
        low = [None]
        verts, weights, faces, uvs = [], [], [], []
        run = [0.0] * (seg + 1)
        for z, a0, a1, ease in rows:
            for k in range(seg + 1):
                a = a0 + (a1 - a0) * k / seg
                c, d, r = self.ring(max(z, 0.05), a, ease)
                run[k] = max(run[k] - 0.01, r)
                p = c + d * run[k]
                p.z = z
                verts.append(p)
                weights.append(weight(p) if weight else self.leg_weights(p, z))
        n = seg + 1
        for i in range(len(rows) - 1):
            for k in range(seg):
                a = i * n + k
                faces.append([a, a + n, a + n + 1, a + 1])
                u0, u1 = k * 0.03 / tile, (k + 1) * 0.03 / tile
                v0, v1 = rows[i][0] / tile, rows[i + 1][0] / tile
                uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
        self.add(name, verts, faces, uvs, mat, weights)

    def apron(self, g, mat, tile):
        top, ln = self.waist_z, g.get("length", 0.45) * self.top / 1.65
        self.panel("apron", [(top - ln * t, -0.55 - t * 0.1, 0.55 + t * 0.1, 0.045 + t * 0.075) for t in [i / 8 for i in range(9)]], mat, tile, seg=10)

    def coat(self, g, mat, tile):
        """open over-robe: sleeves and torso shell + a hanging skirt, split down the front."""
        gap = g.get("open", 0.6)
        sleeves = g.get("sleeves", 0.9)
        base = self.torso_sel(self.waist_z - 0.06, 0.12, sleeves)
        def sel(i):
            p = self.v[i]
            a = math.atan2(p.x, -(p.y - self.spine_y(p.z)))
            if self.is_armish(i):
                return base(i)
            return base(i) and p.z > self.chestlow_z + 0.04 and abs(a) > gap * 0.5
        self.shell("coat", sel, 0.036, mat, tile, smooth=22, hide=False)
        front = self.tube_profile(self.chestlow_z + 0.10, self.waist_z - 0.02, 0.046, 0.004, rows=8, wrinkle=0.001)
        self.loft("coatbody", front, mat, tile, arc=(gap * 0.5, 2 * math.pi - gap * 0.5), weight=lambda p: self.nearest_weights(p, True))
        under = max([x.get("flare", 0.04) for x in self.spec["wear"] if x["kind"] == "skirt"] or [0.04])
        lv = self.tube_profile(self.waist_z, self.hem_z(g.get("bottom", 0.2)), 0.040, max(0.075, under + 0.02), rows=14)
        self.loft("coatskirt", lv, mat, tile, arc=(gap * 0.5, 2 * math.pi - gap * 0.5))
        self.coat_open = gap

    def tiraz(self, g):
        """inscribed bands (robes of honour): upper arms, and the front edges or hem."""
        a, n, rough, tile = fabric("tiraz")
        mat = material(self.id + "_tiraz", a, n, rough, g.get("col", "#ffffff"))
        for s in ("l", "r"):
            p0, p1 = self.heads["upperarm_" + s], self.heads["lowerarm_" + s]
            axis = (p1 - p0).normalized()
            self.arm_ring("tiraz", p0.lerp(p1, 0.55), axis, 0.05, 0.036 if hasattr(self, "coat_open") else 0.019, mat, tile, "upperarm_" + s)
        if hasattr(self, "coat_open"):
            gap = self.coat_open * 0.5
            for sg in (1, -1):
                rows = []
                for i in range(15):
                    z = self.chestlow_z + 0.08 - i / 14 * (self.chestlow_z + 0.08 - self.skirt_bottom_coat())
                    flare = max(0.0, (self.waist_z - z) / self.waist_z) * 0.09
                    a0, a1 = sg * gap, sg * (gap + 0.16)
                    rows.append((z, min(a0, a1), max(a0, a1), 0.042 + flare))
                self.panel("tirazfront", rows, mat, tile, seg=2)
        else:
            bottom = getattr(self, "skirt_bottom", self.knee_z)
            self.loft("tirazhem", self.tube_profile(self.waist_z, bottom, 0.022, 0.056, rows=18)[-3:], mat, 0.08)

    def skirt_bottom_coat(self):
        c = [g for g in self.spec["wear"] if g["kind"] == "coat"][0]
        return self.hem_z(c.get("bottom", 0.2))

    def arm_ring(self, name, centre, axis, width, ease, mat, tile, bone):
        side = axis.orthogonal().normalized()
        other = axis.cross(side).normalized()
        seg = 20
        verts, faces, uvs = [], [], []
        for j, o in enumerate((-width / 2, width / 2)):
            c = centre + axis * o
            for k in range(seg + 1):
                a = 2 * math.pi * k / seg
                d = side * math.cos(a) + other * math.sin(a)
                hit = self.body_bvh.ray_cast(c, d, 0.14)  # from inside the limb to its skin
                r = hit[3] if hit[0] else 0.045
                verts.append(c + d * (r + ease))
        for k in range(seg):
            faces.append([k, k + 1, k + seg + 2, k + seg + 1])
            u0, u1 = k / seg * 0.3 / tile, (k + 1) / seg * 0.3 / tile
            uvs.append([(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
        self.add(name, verts, faces, uvs, mat, [{bone: 1.0}] * len(verts))

    # -------------------------------------------------- shoulders: mantles, shawls, collars, sashes
    def drape(self, name, neck_r, length, ease, mat, tile, arc, drop_back=0.0, seg=56, flare_back=0.0):
        """a cloth lying on the shoulders: smooth rings widening from the neck over the shoulders and chest."""
        rows = 12
        sh = abs(self.heads["upperarm_l"].x)
        z0 = self.neck_z + 0.012
        angs = [arc[0] + (arc[1] - arc[0]) * k / seg for k in range(seg + 1)]
        grid = []
        run = [neck_r + 0.004] * (seg + 1)
        for i in range(rows + 1):
            t = i / rows
            row, zs = [], []
            for k, a in enumerate(angs):
                back = max(0.0, -math.cos(a))
                side = abs(math.sin(a))
                depth = length * (1 + drop_back * back) * (1 - 0.35 * side)
                z = z0 - depth * (0.25 * t + 0.75 * t * t) - 0.03 * min(1.0, t * 3)
                d = Vector((math.sin(a), -math.cos(a), 0))
                c = Vector((0, self.spine_y(z), z))
                hit = self.body_bvh.ray_cast(c + d * (sh + 0.07), -d, sh + 0.07)
                surface = (hit[0] - c).dot(d) + ease if hit[0] else 0.0
                limit = neck_r + t ** 0.7 * (sh + 0.05 - neck_r)
                run[k] = max(run[k], min(max(surface, neck_r + t * 0.03), limit + ease))
                row.append(run[k])
                zs.append(z)
            for _ in range(4):
                row = [max(row[k], (row[max(k - 1, 0)] + row[min(k + 1, seg)]) / 2) for k in range(seg + 1)]
            grid.append([(row[k], zs[k]) for k in range(seg + 1)])
        verts, weights, faces, uvs = [], [], [], []
        for i in range(rows + 1):
            for k, a in enumerate(angs):
                r, z = grid[i][k]
                p = Vector((math.sin(a) * r, self.spine_y(z) - math.cos(a) * r, z))
                verts.append(p)
                weights.append(self.nearest_weights(p, True))
        n = seg + 1
        for i in range(rows):
            for k in range(seg):
                q = i * n + k
                faces.append([q, q + n, q + n + 1, q + 1])
                if "usekh" in mat.name:
                    u0, u1, v0, v1 = k / seg, (k + 1) / seg, 1 - i / rows, 1 - (i + 1) / rows
                else:
                    u0, u1 = k / seg * 1.2 / tile, (k + 1) / seg * 1.2 / tile
                    v0, v1 = -i / rows * length / tile, -(i + 1) / rows * length / tile
                uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
        self.add(name, verts, faces, uvs, mat, weights)

    def neck_radius(self):
        z = self.neck_z + 0.02
        c, d, r = self.ring(z, math.pi / 2)
        return min(0.09, r)

    def cape(self, g, mat, tile):
        ln = g.get("length", 0.5) * self.top / 1.65
        a0, a1 = math.pi * 0.52, math.pi * 1.48
        rows = []
        for i in range(13):
            t = i / 12
            z = self.shoulder_z + 0.02 - ln * 1.35 * t
            rows.append((z, a0 + 0.1 * t, a1 - 0.1 * t, 0.040 + t * 0.07))
        self.panel("cape", rows, mat, tile, seg=18, weight=lambda p: self.nearest_weights(p, True) if p.z > self.hip_z else self.leg_weights(p, 0))
        if g.get("collar"):
            self.drape("mantle", self.neck_radius() + 0.005, 0.15, 0.045, mat, tile, (0.2, 2 * math.pi - 0.2), drop_back=0.4)
        else:
            self.drape("yoke", self.neck_radius(), 0.14, 0.036, mat, tile, (math.pi * 0.35, math.pi * 1.65), drop_back=0.3)

    def sash(self, mat, tile, width):
        def lv(off):
            def fn(a):
                z = self.waist_z + 0.04 + (self.shoulder_z - 0.06 - self.waist_z) * (0.5 + 0.5 * math.sin(a)) + off
                c, d, r = self.ring(min(z, self.shoulder_z - 0.01), a, 0.026)
                p = c + d * r
                p.z = z
                return p
            return (off, fn)
        self.loft("sash", [lv(width / 2), lv(0), lv(-width / 2)], mat, tile, weight=lambda p: self.nearest_weights(p, True))

    def beads(self, g):
        mat = flat_mat(self.id, g["col"], 0.45)
        r = g.get("radius", 0.09)
        for k in range(38):
            a = 2 * math.pi * k / 38
            front = max(0.0, math.cos(a))
            nr = self.neck_radius()
            p = Vector((math.sin(a) * (nr + 0.01 + r * 0.25 * front), 0, self.neck_z + 0.02 - r * front ** 1.5))
            c, d, rr = self.ring(p.z, math.atan2(p.x, math.cos(a) * 0.09 + 1e-4), 0.030)
            p = Vector((p.x, c.y - math.cos(a) * rr, p.z))
            if math.cos(a) <= 0.2:
                p = c + d * rr
                p.z = self.neck_z + 0.015
            self.blob("bead", p, (0.010, 0.010, 0.012), mat, self.nearest_weights(p), 6, 4)

    # -------------------------------------------------- small solids
    def blob(self, name, c, radii, mat, weights, seg=16, rings=10, rot=None, uv_scale=1.0):
        verts, faces, uvs = [], [], []
        for i in range(rings + 1):
            th = math.pi * i / rings
            for k in range(seg + 1):
                ph = 2 * math.pi * k / seg
                p = Vector((math.sin(th) * math.sin(ph) * radii[0], -math.sin(th) * math.cos(ph) * radii[1], math.cos(th) * radii[2]))
                if rot:
                    p = rot @ p
                verts.append(c + p)
        n = seg + 1
        for i in range(rings):
            for k in range(seg):
                a = i * n + k
                faces.append([a, a + n, a + n + 1, a + 1])
                uvs.append([((k) / seg * uv_scale, 1 - i / rings), (k / seg * uv_scale, 1 - (i + 1) / rings),
                            ((k + 1) / seg * uv_scale, 1 - (i + 1) / rings), ((k + 1) / seg * uv_scale, 1 - i / rings)])
        self.add(name, verts, faces, uvs, mat, [weights] * len(verts))

    def tube(self, name, pts, radii, mat, weights, seg=12, cap=True, tile=0.2):
        verts, faces, uvs, ws = [], [], [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            s = d.orthogonal().normalized() if i == 0 else (s - d * s.dot(d)).normalized()  # noqa: F821
            o = d.cross(s)
            for k in range(seg + 1):
                a = 2 * math.pi * k / seg
                q = p + (s * math.cos(a) + o * math.sin(a)) * radii[i]
                verts.append(q)
                ws.append(weights(q) if callable(weights) else weights)
        n = seg + 1
        dist = 0.0
        for i in range(len(pts) - 1):
            d1 = dist + (pts[i + 1] - pts[i]).length
            for k in range(seg):
                a = i * n + k
                faces.append([a, a + 1, a + n + 1, a + n])
                u0, u1 = k / seg, (k + 1) / seg
                uvs.append([(u0, dist / tile), (u1, dist / tile), (u1, d1 / tile), (u0, d1 / tile)])
            dist = d1
        if cap:
            for end, order in ((0, True), (len(pts) - 1, False)):
                ring = [end * n + k for k in range(seg)]
                faces.append(ring[::-1] if order else ring)
                uvs.append([(0, 0)] * seg)
        self.add(name, verts, faces, uvs, mat, ws)

    # -------------------------------------------------- headgear and hair pieces
    HEAD = {"head": 1.0}

    def skull(self, a, th, ease):
        """point on the actual head: spherical coords around a centre inside the skull."""
        c = Vector((0, self.head_c.y + 0.008, self.eye_z + 0.005))
        d = Vector((math.sin(th) * math.sin(a), -math.sin(th) * math.cos(a), math.cos(th)))
        far = self.body_bvh.ray_cast(c + d * 0.30, -d, 0.30)
        r = (far[0] - c).length if far[0] else 0.09
        return c + d * (min(r, 0.16 if th < 1.75 else 0.115) + ease)

    def cover(self, name, mat, tile, ease, front, side, back, thick=None, seg=40, rows=14):
        """a fitted head cover. front/side/back = how far down (polar angle) it reaches."""
        verts, faces, uvs = [], [], []
        for i in range(rows + 1):
            for k in range(seg + 1):
                a = 2 * math.pi * k / seg
                c = math.cos(a)
                limit = side + (front - side) * max(0, c) ** 2 + (back - side) * max(0, -c) ** 2
                th = max(0.001, limit * i / rows)
                e = ease + (thick(a, i / rows) if thick else 0)
                verts.append(self.skull(a, th, e))
        n = seg + 1
        for i in range(rows):
            for k in range(seg):
                a = i * n + k
                faces.append([a, a + n, a + n + 1, a + 1])
                u0, u1 = k / seg * 0.6 / tile, (k + 1) / seg * 0.6 / tile
                v0, v1 = i / rows * 0.2 / tile, (i + 1) / rows * 0.2 / tile
                uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
        self.add(name, verts, faces, uvs, mat, [self.HEAD] * len(verts))

    def curtain(self, name, mat, tile, top_z, bottom_z, a0, a1, r0, r1, seg=28, rows=10, fold=0.006):
        """cloth/hair hanging from around the head, resting on shoulders and back."""
        verts, faces, uvs, ws = [], [], [], []
        for i in range(rows + 1):
            t = i / rows
            z = top_z + (bottom_z - top_z) * t
            for k in range(seg + 1):
                a = a0 + (a1 - a0) * k / seg
                d = Vector((math.sin(a), -math.cos(a), 0))
                c = Vector((0, self.head_c.y + 0.008, z))
                r = r0 + (r1 - r0) * t + fold * math.sin(a * 11) * t
                if z < self.neck_z + 0.03:
                    cc, dd, rr = self.ring(z, a, 0.045)
                    r = max(r, (cc + dd * rr - c).dot(d))
                p = c + d * r
                verts.append(p)
                if z > self.neck_z + 0.04:
                    ws.append(self.HEAD)
                else:
                    f = min(1.0, (self.neck_z + 0.04 - z) / 0.12)
                    ws.append({"head": 1 - f, "spine_03": f})
        n = seg + 1
        for i in range(rows):
            for k in range(seg):
                a = i * n + k
                faces.append([a, a + n, a + n + 1, a + 1])
                u0, u1 = k / seg * 0.5 / tile, (k + 1) / seg * 0.5 / tile
                v0, v1 = -i / rows * (top_z - bottom_z) / tile, -(i + 1) / rows * (top_z - bottom_z) / tile
                uvs.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
        self.add(name, verts, faces, uvs, mat, ws)

    def headwig(self, g, mat, tile):
        ln = g.get("length", 0.08)
        self.cover("wig", mat, tile, 0.016, 0.88, 1.75, 2.15, thick=lambda a, t: 0.008 * t)
        bottom = self.eye_z - 0.06 - ln
        self.curtain("wigfall", mat, tile, self.eye_z + 0.015, bottom, 1.12, 2 * math.pi - 1.12, self.head_rx + 0.018, self.head_rx + 0.035)
        if ln > 0.12:  # lappets resting on the chest
            for sg in (1, -1):
                a = sg * 0.95
                pts, rad = [], []
                for i in range(7):
                    t = i / 6
                    z = self.eye_z + 0.01 - t * (self.eye_z - self.chestlow_z - 0.05)
                    cc, dd, rr = self.ring(min(z, self.neck_z + 0.03), a, 0.04)
                    x = sg * (self.head_rx + 0.008 - 0.01 * t)
                    y = (cc + dd * rr).y if z < self.neck_z else self.head_c.y - 0.01
                    pts.append(Vector((x, y, z)))
                    rad.append(0.026 - 0.006 * t)
                self.tube("lappet", pts, rad, mat, lambda p: self.HEAD if p.z > self.neck_z + 0.03 else {"spine_03": 1.0}, 10, tile=tile)

    def headcloth(self, g, mat, tile):
        self.cover("cloth", mat, tile, 0.014, 0.92, 1.55, 2.05, thick=lambda a, t: 0.003 * math.sin(a * 9) * t)
        back = self.eye_z - g.get("drop", 0.1)
        self.curtain("clothtail", mat, tile, self.eye_z - 0.01, back, math.pi * 0.7, math.pi * 1.3, self.head_rx + 0.01, self.head_rx - 0.025, fold=0.01)
        self.cover("clothband", mat, tile, 0.021, 0.95, 1.42, 1.9, rows=2) if False else None

    def veil(self, g, mat, tile):
        self.cover("veil", mat, tile, 0.016, 0.90, 1.9, 2.35, thick=lambda a, t: 0.004 * math.sin(a * 8) * t)
        bottom = self.shoulder_z - g.get("length", 0.3) * self.top / 1.65
        self.curtain("veilfall", mat, tile, self.eye_z + 0.0, bottom, 0.95, 2 * math.pi - 0.95, self.head_rx + 0.020, self.head_rx + 0.075, seg=40, rows=18, fold=0.012)
        self.curtain("veilchin", mat, tile, self.head_z - 0.045, self.neck_z - 0.09, -1.1, 1.1, self.head_rx + 0.004, self.head_rx + 0.03, seg=18, rows=8)

    def cap(self, g, mat, tile):
        self.cover("cap", mat, tile, 0.019, 0.82, 1.25, 1.7)

    def turban(self, g, mat, tile):
        size = g.get("size", 1.0)
        tall = 0.035 if g.get("tall") else 0.0
        self.cover("turbanbase", mat, tile, 0.018 + 0.012 * size, 0.84, 1.38, 1.8, thick=lambda a, t: 0.004 * math.sin(a * 3 + t * 14) * t)
        zc = self.eye_z + 0.075
        for j in range(5):  # wrapped coils, each tilted a different way
            tilt = (0.020 if j % 2 else -0.020) * (1 if j < 4 else 0.3)
            pts, rad = [], []
            for k in range(33):
                a = 2 * math.pi * k / 32
                th = math.acos(max(-1, min(1, (zc + (j * 0.016 - 0.022) - self.eye_z) / 0.13)))
                p = self.skull(a, th, 0.016 + 0.014 * size * (1 - j / 7))
                p.z = zc + j * 0.016 * size - 0.022 + tilt * math.sin(a + j) + 0.012 * math.cos(a)
                pts.append(p)
                rad.append(0.012 * size)
            self.tube("coil", pts, rad, mat, self.HEAD, 10, cap=False, tile=tile)
        top = self.skull(0, 0.001, 0.0)
        self.blob("crown", Vector((0, self.head_c.y + 0.012, top.z - 0.004 + tall)), (0.07 * size, 0.075 * size, 0.032 + tall), mat, self.HEAD, 24, 12, uv_scale=3)
        tail = g.get("tail", 0.1)
        self.curtain("turbantail", mat, tile, self.eye_z + 0.07, self.eye_z + 0.07 - tail * 1.5, math.pi * 0.88, math.pi * 1.12, self.head_rx + 0.03, self.head_rx + 0.04, seg=8, fold=0.004)

    def taylasan(self, g, mat, tile):
        top = self.skull(0, 0.001, 0.0).z
        self.curtain("taylasan", mat, tile, self.eye_z + 0.10, self.shoulder_z - 0.20, math.pi * 0.46, math.pi * 1.54, self.head_rx + 0.040, self.head_rx + 0.085, seg=36, rows=18, fold=0.008)
        _ = top

    def head_band(self, g):
        mat = flat_mat(self.id, g["col"], 0.4, 0.8 if g["col"] == "#d9a93a" else 0.0)
        pts = []
        for k in range(41):
            a = 2 * math.pi * k / 40
            p = self.skull(a, 1.08 + 0.32 * max(0, -math.cos(a)), 0.030)
            pts.append(p)
        self.tube("band", pts, [0.0075] * len(pts), mat, self.HEAD, 8, cap=False)

    def sidelock(self, g):
        a, n, rough, tile = fabric("hairfab")
        mat = material(self.id + "_lock", a, n, rough, g["col"])
        x = -(self.head_rx + 0.008)
        pts = [Vector((x * 0.9, self.head_c.y, self.eye_z + 0.06)), Vector((x * 1.08, self.head_c.y - 0.01, self.eye_z + 0.015)),
               Vector((x * 1.12, self.head_c.y - 0.012, self.eye_z - 0.06)), Vector((x * 1.05, self.head_c.y - 0.03, self.eye_z - 0.12)),
               Vector((x * 0.9, self.head_c.y - 0.045, self.eye_z - 0.15))]
        self.tube("sidelock", pts, [0.016, 0.019, 0.017, 0.013, 0.005], mat, self.HEAD, 10, tile=0.05)

    def beard(self, b):
        """grown from the jaw and upper-lip faces of this head; long beards hang below the chin."""
        a, n, rough, tile = fabric("fur")
        mat = material(self.id + "_beard", a, n, 0.8, b["col"])
        mouth_z = float(np.mean([self.v[i].z for i in GROUP_VERTS.get("joint-mouth", GROUP_VERTS["joint-head"])]))
        chin = min((self.v[i] for i in range(NBODY) if abs(self.v[i].x) < 0.012 and VW[i].get("head", 0) > 0.5 and self.v[i].y < self.head_c.y - 0.04), key=lambda p: p.z)
        nose_i = min((i for i in range(NBODY) if abs(self.v[i].x) < 0.012 and abs(self.v[i].z - (self.eye_z - 0.04)) < 0.03), key=lambda i: self.v[i].y)
        lip_z = chin.z + (self.v[nose_i].z - chin.z) * 0.47
        length = b["length"]

        def sel(i):
            p = self.v[i]
            if VW[i].get("head", 0) < 0.25 or p.y > self.head_c.y + 0.005:
                return False
            side = min(1.0, abs(p.x) / (self.head_rx * 0.85))
            upper = lip_z - 0.022 + side ** 2 * 0.062
            if self.body_bvh.ray_cast(p + self.normals[i] * 0.003, self.normals[i], 0.04)[0]:
                return False  # inside the mouth
            mustache = abs(p.x) < 0.03 and lip_z + 0.012 < p.z < lip_z + 0.024
            return (chin.z - 0.014 < p.z < upper) or mustache
        faces = [vs for g, vs, _ in BASE_FACES if g == "body" and all(sel(i) for i in vs)]
        ids = sorted({i for vs in faces for i in vs})
        idx = {i: k for k, i in enumerate(ids)}
        pos = []
        for i in ids:
            p = self.v[i]
            under = max(0.0, min(1.0, (lip_z - p.z) / max(0.01, lip_z - chin.z)))
            centre = max(0.0, 1 - abs(p.x) / 0.065)
            grow = 0.004 + min(0.014, length * 0.35) * under
            q = p + self.normals[i] * (grow + self.rng.uniform(0, 0.004))
            q.z -= length * under ** 2 * centre
            q.y -= length * 0.12 * under * centre
            pos.append(q)
        if faces:
            uvs = [[(self.v[i].x / 0.12, self.v[i].z / 0.12) for i in vs] for vs in faces]
            self.add("beard", pos, [[idx[i] for i in vs] for vs in faces], uvs, mat, [self.HEAD] * len(ids))
        if length >= 0.04:
            c = Vector((0, chin.y + 0.018, chin.z - length * 0.35))
            self.tube("beardfall", [Vector((0, chin.y + 0.02, chin.z + 0.008)), c, Vector((0, chin.y + 0.012, chin.z - length * 0.85))],
                      [0.036, 0.030 + length * 0.05, 0.004], mat, self.HEAD, 14, tile=0.1)

    # -------------------------------------------------- feet and hands
    def footwear(self, kind, col, height=0.09):
        mat = fab_mat("leather", col, self.id)
        ankle = self.heads["foot_l"].z

        def isfoot(i):
            return sum(w for b, w in VW[i].items() if b.startswith(("foot", "ball", "calf"))) > 0.5
        if kind == "shoes":
            def sel(i):
                return isfoot(i) and self.v[i].z < ankle + height * 0.5
            self.shell("shoe", sel, 0.008, mat, 0.3, smooth=12)
        else:
            self.shell("sole", lambda i: isfoot(i) and self.v[i].z < 0.022, 0.006, mat, 0.3, smooth=2, hide=False)
            self.shell("strap", lambda i: isfoot(i) and self.v[i].z < ankle and -0.075 < self.v[i].y - self.heads["foot_l"].y < -0.045, 0.006, mat, 0.3, smooth=1, hide=False)
            self.shell("anklestrap", lambda i: isfoot(i) and ankle - 0.005 < self.v[i].z < ankle + 0.022, 0.006, mat, 0.3, smooth=1, hide=False)

    def grip(self, side):
        h = self.heads["hand_" + side]
        m = self.heads["middle_01_" + side]
        return h.lerp(m, 0.8) + Vector((0, -0.02, -0.005))

    def hand_item(self, item):
        side = "l" if item in ("notebook", "scroll") else "r"
        if item == "jar":
            side = "l"
        p = self.grip(side)
        w = {"hand_" + side: 1.0}
        wood = fab_mat("leather", "#7a5530", self.id)
        out = 0.025 if p.x > 0 else -0.025
        if item in ("staff", "spear"):
            top = self.top * (1.08 if item == "spear" else 0.92)
            base = Vector((p.x + out, p.y - 0.01, 0.06))
            pts = [base.lerp(Vector((p.x + out, p.y - 0.01, top)), t) for t in (0, 0.25, 0.5, 0.75, 1)]
            self.tube(item, pts, [0.016, 0.017, 0.017, 0.016, 0.014], wood, w, 10)
            if item == "spear":
                stone = flat_mat(self.id, "#6a625a", 0.5)
                tip = pts[-1]
                self.tube("tip", [tip, tip + Vector((0, 0, 0.05)), tip + Vector((0, 0, 0.17))], [0.016, 0.038, 0.001], stone, w, 5)
                self.tube("lash", [tip - Vector((0, 0, 0.05)), tip + Vector((0, 0, 0.01))], [0.023, 0.023], flat_mat(self.id, "#c9a674"), w, 10)
            else:
                self.blob("knob", pts[-1], (0.028, 0.028, 0.035), wood, w)
        elif item == "scroll":
            paper = fab_mat("linen", "#e7d6a8", self.id)
            self.tube("scroll", [p + Vector((0.0, 0.09, 0)), p + Vector((0.0, -0.11, 0))], [0.027, 0.027], paper, w, 14)
            self.tube("tie", [p + Vector((0, -0.012, 0)), p + Vector((0, 0.008, 0))], [0.029, 0.029], flat_mat(self.id, "#a8482a"), w, 14, cap=False)
        elif item == "flail":
            gold = flat_mat(self.id, "#d9a93a", 0.35, 0.8)
            self.tube("rod", [p + Vector((out, 0, -0.20)), p + Vector((out, 0, 0.30))], [0.014, 0.014], gold, w, 10)
            self.blob("rodtop", p + Vector((out, 0, 0.32)), (0.03, 0.03, 0.04), flat_mat(self.id, "#2c5fa8"), w)
        elif item == "notebook":
            self.box(p + Vector((0.01, -0.01, -0.03)), (0.028, 0.12, 0.17), flat_mat(self.id, "#3a2c1c"), w)
            self.box(p + Vector((0.01, -0.012, -0.03)), (0.034, 0.105, 0.155), fab_mat("linen", "#efe5ca", self.id), w)
        elif item == "jar":
            clay = fab_mat("hide", "#b86c3e", self.id)
            c = p + Vector((0.06, 0.0, -0.10))
            prof = [(-0.14, 0.045), (-0.11, 0.085), (-0.02, 0.115), (0.06, 0.095), (0.10, 0.045), (0.14, 0.040), (0.155, 0.058)]
            self.tube("jar", [c + Vector((0, 0, z)) for z, _ in prof], [r for _, r in prof], clay, w, 20, tile=0.3)

    def box(self, c, size, mat, weights):
        sx, sy, sz = (s / 2 for s in size)
        v = [c + Vector((x * sx, y * sy, z * sz)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
        self.add("box", v, f, [[(0, 0), (1, 0), (1, 1), (0, 1)]] * 6, mat, [weights] * 8)

    def pouch(self, g, a=-0.9, scale=1.0, strap=False):
        mat = fab_mat("leather", g["col"], self.id)
        z = self.waist_z - 0.09
        c, d, r = self.ring(z, a, 0.08)
        if strap:
            z = self.hip_z + 0.02
            c, d, r = self.ring(z, a, 0.13)
        p = c + d * r
        rot = Matrix.Rotation(a, 3, "Z")
        w = {"pelvis": 1.0}
        self.blob("pouch", p, (0.07 * scale, 0.038 * scale, 0.065 * scale), mat, w, 16, 10, rot=rot, uv_scale=2)
        self.blob("flap", p + Vector((0, 0, 0.025 * scale)) + d * 0.008, (0.072 * scale, 0.040 * scale, 0.036 * scale), mat, w, 16, 8, rot=rot, uv_scale=2)
        self.blob("clasp", p + d * 0.048 * scale, (0.012, 0.012, 0.012), flat_mat(self.id, "#d9a93a", 0.3, 0.8), w, 8, 6)

    # -------------------------------------------------- body, face, hair from the packs
    def proxy(self, folder, name, mat, weights=None, scale_out=1.0, d=None, hide=False, ease=0.0):
        """fit a MakeHuman .mhclo asset (eyes, brows, lashes, hair, clothes) to this body.
        hide: drop the body faces the asset lists under delete_verts (skin under the cloth).
        ease: push the fitted cloth out along the body normal (metres) so it never pokes through."""
        d = d or os.path.join(SYS, folder, name)
        clo = os.path.join(d, name + ".mhclo")
        lines = open(clo, encoding="utf-8", errors="ignore").read().splitlines()
        scale = [1.0, 1.0, 1.0]
        obj = None
        fit = []
        reading = False
        deleting = False
        for line in lines:
            p = line.split()
            if not p or p[0].startswith("#"):
                continue
            if p[0] == "delete_verts":
                deleting, reading = True, False
                continue
            if deleting:
                if not p[0][0].isdigit():
                    deleting = False
                elif hide:
                    k = 0
                    while k < len(p):
                        if k + 2 < len(p) and p[k + 1] == "-":
                            self.covered.update(range(int(p[k]), int(p[k + 2]) + 1))
                            k += 3
                        else:
                            self.covered.add(int(p[k]))
                            k += 1
                    continue
                else:
                    continue
            if p[0] in ("x_scale", "y_scale", "z_scale"):
                ax = "xyz".index(p[0][0])
                scale[ax] = abs(self.co[int(p[1])][ax] - self.co[int(p[2])][ax]) / float(p[3])
            elif p[0] == "obj_file":
                obj = p[1]
            elif p[0] == "verts":
                reading = True
            elif reading:
                if p[0] == "material":
                    continue
                if len(p) == 1 and p[0].isdigit():
                    i = int(p[0])
                    fit.append(((i,), (1.0,), (0, 0, 0)))
                elif len(p) == 9:
                    fit.append((tuple(int(x) for x in p[:3]), tuple(float(x) for x in p[3:6]), tuple(float(x) for x in p[6:])))
                else:
                    reading = False
        _, uv, faces = load_obj(os.path.join(d, obj))
        verts, ws = [], []
        for ids, bw, off in fit:
            q = np.zeros(3)
            for i, w in zip(ids, bw):
                q += self.co[i] * w
            q += np.array(off) * np.array(scale)
            v = to_bl(q)
            if ease:
                n = Vector()
                for i, w in zip(ids, bw):
                    if i < len(self.normals):
                        n += self.normals[i] * max(w, 0)
                if n.length > 1e-6:
                    v = v + n.normalized() * ease
            verts.append(v)
            if weights:
                ws.append(weights)
            else:
                mix = {}
                for i, w in zip(ids, bw):
                    for b, v in VW[i].items():
                        mix[b] = mix.get(b, 0) + v * max(w, 0)
                ws.append(mix or {"head": 1.0})
        if scale_out != 1.0:
            c = sum(verts, Vector()) / len(verts)
            verts = [c + (v - c) * scale_out for v in verts]
        fs = [vs for _, vs, _ in faces]
        assert max(max(f) for f in fs) < len(verts), "%s: fit has %d verts, mesh needs more" % (name, len(verts))
        uvs = [[uv[t] for t in ts] for _, _, ts in faces]
        return self.add(name, verts, fs, uvs, mat, ws)

    def garment(self, g):
        """a real CC0 clothing mesh (MakeHuman community packs), fitted, skinned, tinted to the costume colour."""
        name = g["name"]
        d = find_asset(name)
        mhmat = asset_mhmat(d, name)
        diff = mhmat_tex(mhmat, "diffuseTexture")
        nrm = mhmat_tex(mhmat, "normalmapTexture")
        cut = g.get("cut", False)
        key = lambda p: "clo_" + os.path.splitext(os.path.basename(p))[0].lower().replace(" ", "_")  # same source file -> one texture
        alb = neutral_tex(diff, key(diff), g.get("texsize", 1024), g.get("pct", 85), keep_alpha=cut) if diff and os.path.exists(diff) else fabric(g.get("fab", "linen"))[0]
        if nrm and os.path.exists(nrm):
            dst = os.path.join(TEX, key(nrm) + ".jpg")
            if not os.path.exists(dst):
                img = bpy.data.images.load(nrm)
                img.colorspace_settings.name = "Non-Color"
                if img.size[0] > 1024:
                    img.scale(1024, 1024)
                img.filepath_raw = dst
                img.file_format = "JPEG"
                img.save()
                bpy.data.images.remove(img)
            nrm = dst
        else:
            nrm = fabric(g.get("fab", "linen"))[1]
        mat = material("%s_clo_%s_%s" % (self.id, name, g["col"].lstrip("#")), alb, nrm, g.get("rough", 0.85), g["col"], cut=cut)
        ob = self.proxy(None, name, mat, d=d, hide=g.get("hide", True), ease=g.get("ease", 0.004), scale_out=g.get("scale", 1.0))
        if g.get("hide_bones"):  # skin fully owned by bones the garment covers is never seen: drop it (saves triangles)
            pre = tuple(g["hide_bones"])
            for i in range(NBODY):
                if sum(w for b, w in VW[i].items() if b.startswith(pre)) > 0.97:
                    self.covered.add(i)
        if g.get("shift"):  # metres, Blender axes (+y = backwards, +z = up); head pieces only
            sx, sy, sz = g["shift"]
            for v in ob.data.vertices:
                f = max(0.0, min(1.0, (v.co.z - self.neck_z) / 0.06)) if g.get("shift_head_only", True) else 1.0
                v.co += Vector((sx, sy, sz)) * f
        self.decimate(ob, g.get("decimate", 1.0))

    PART_DECIMATE = {"shoe": 0.4, "coil": 0.6, "sole": 0.35, "toigo_blunt_bob": 0.7, "toigo_blunt_bob_with_bangs": 0.7}  # dense generated parts that read the same with fewer triangles

    def decimate(self, ob, ratio):
        if ratio >= 1.0:
            return
        mod = ob.modifiers.new("dec", "DECIMATE")
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_move_to_index(modifier="dec", index=0)
        bpy.ops.object.modifier_apply(modifier="dec")

    def body_mesh(self):
        skin, tone = self.spec["skin"]
        # MakeHuman skins are already brown for african/asian: tint gently towards the wanted tone
        base = {"young_caucasian_male": "#d8a88a", "young_caucasian_female": "#dcae92", "young_caucasian_male2": "#d4a386",
                "middleage_caucasian_male": "#cf9d80", "middleage_caucasian_female": "#d6a88c", "old_caucasian_male": "#cc9c82"}.get(skin)
        if base is None:
            base = {"young_african_male": "#8a5a40", "middleage_african_male": "#855640", "old_african_male": "#80584a",
                    "middleage_african_female": "#8e5e46", "old_african_female": "#86604e", "young_asian_female": "#d2a17c"}.get(skin, "#b08060")
        fac = [min(1.0, 0.25 + 0.75 * a / max(b, 1e-3)) for a, b in zip(hexlin(tone), hexlin(base))]
        mat = material(self.id + "_skin", skin_tex(skin), None, 0.62)
        TINTS[mat.name] = fac
        faces = [(vs, ts) for g, vs, ts in BASE_FACES if g == "body" and not all(i in self.covered for i in vs)]
        ids = sorted({i for vs, _ in faces for i in vs})
        idx = {i: k for k, i in enumerate(ids)}
        self.add("body", [self.v[i] for i in ids], [[idx[i] for i in vs] for vs, _ in faces],
                 [[BASE_UV[t] for t in ts] for _, ts in faces], mat, [VW[i] for i in ids])

    def face(self):
        eye = self.spec["eyes"]
        tex = copy_tex(mhmat_diffuse(os.path.join(SYS, "eyes", "materials", eye + ".mhmat")), "eye_" + eye)
        # the low-poly eye proxy lives in eyes/low-poly
        self.proxy("eyes", "low-poly", material("eye_" + eye, tex, None, 0.12, cut=True))
        brow, col = self.spec["brows"]
        tex = copy_tex(mhmat_diffuse(os.path.join(SYS, "eyebrows", brow, brow + ".mhmat")), "brow_" + brow)
        self.proxy("eyebrows", brow, material("%s_brow" % self.id, tex, None, 0.8, col, cut=True), self.HEAD)
        if self.spec.get("lashes"):
            tex = copy_tex(mhmat_diffuse(os.path.join(SYS, "eyelashes", "eyelashes01", "eyelashes01.mhmat")), "lashes")
            self.proxy("eyelashes", "eyelashes01", material("lashes", tex, None, 0.8, "#201812", cut=True), self.HEAD)
        if self.spec.get("hair"):
            hair, col = self.spec["hair"]
            d = find_asset(hair)
            src = mhmat_diffuse(asset_mhmat(d, hair))
            tex = neutral_tex(src, "hair_%s" % hair)  # neutral luminance so any hair colour can be tinted on
            self.proxy("hair", hair, material("%s_hair" % self.id, tex, None, 0.55, col, cut=True), d=d)

    # -------------------------------------------------- assemble
    def build(self):
        self.face()
        order = {"legs": 0, "top": 1, "skirt": 2, "coat": 3, "sandals": 4, "shoes": 4}
        for g in sorted(self.spec["wear"], key=lambda g: order.get(g["kind"], 9)):
            k = g["kind"]
            mat, tile = None, 0.25
            if "fab" in g:
                mat = fab_mat(g["fab"], g["col"], self.id)
                tile = fabric(g["fab"])[3]
            if k == "garment":
                self.garment(g)
            elif k == "top":
                self.top_garment(g, mat, tile)
            elif k == "legs":
                self.legs_garment(g, mat, tile)
            elif k == "skirt":
                self.skirt(g, mat, tile)
            elif k == "coat":
                self.coat(g, mat, tile)
            elif k == "belt":
                self.belt(g, mat, tile)
            elif k == "apron":
                self.apron(g, mat, tile)
            elif k == "cape":
                self.cape(g, mat, tile)
            elif k == "shawl":
                self.drape("shawl", self.neck_radius(), g.get("length", 0.2), 0.030, mat, tile, (0.35, 2 * math.pi - 0.35), drop_back=0.5)
            elif k == "collar":
                self.drape("usekh", self.neck_radius() - 0.004, g.get("radius", 0.1), 0.030, mat, 1.0, (0.0, 2 * math.pi), seg=64)
            elif k == "wrap":
                self.drape("wrap", self.neck_radius() + 0.02, 0.19, 0.030, mat, tile, (0.15, math.pi * 1.2), drop_back=0.5)
                self.sash(mat, tile, 0.13)
            elif k == "sash":
                self.sash(mat, tile, g["width"])
            elif k == "pelt":
                self.sash(mat, tile, 0.17)
                self.drape("pelt", self.neck_radius() + 0.015, 0.2, 0.034, mat, tile, (0.1, math.pi * 1.15), drop_back=0.6)
                self.apron(dict(length=0.34), mat, tile)
            elif k == "beads":
                self.beads(g)
            elif k == "headwig":
                self.headwig(g, mat, tile)
            elif k == "headcloth":
                self.headcloth(g, mat, tile)
            elif k == "veil":
                self.veil(g, mat, tile)
            elif k == "cap":
                self.cap(g, mat, tile)
            elif k == "turban":
                self.turban(g, mat, tile)
            elif k == "taylasan":
                self.taylasan(g, mat, tile)
            elif k == "band":
                self.head_band(g)
            elif k == "sidelock":
                self.sidelock(g)
            elif k == "tiraz":
                self.tiraz(g)
            elif k == "sandals":
                self.footwear("sandals", g["col"])
            elif k == "shoes":
                self.footwear("shoes", g["col"], g.get("height", 0.09))
            elif k == "pouch":
                self.pouch(g)
            elif k == "satchel":
                self.pouch(g, a=1.35, scale=1.7, strap=True)
                self.sash(fab_mat("leather", g["col"], self.id), 0.3, 0.035)
            elif k == "penbox":
                c, d, r = self.ring(self.waist_z - 0.015, -0.55, 0.062)
                q = c + d * r
                self.tube("penbox", [q + Vector((-0.09, 0, 0.0)), q + Vector((0.09, 0, 0.015))], [0.022, 0.022], flat_mat(self.id, g["col"], 0.35, 0.7), {"pelvis": 1.0}, 8)
            elif k == "armbands":
                m = flat_mat(self.id, g["col"], 0.35, 0.8 if g["col"] == "#d9a93a" else 0.0)
                for s in ("l", "r"):
                    for a_, b_, t, bone in (("upperarm_", "lowerarm_", 0.55, "upperarm_"), ("lowerarm_", "hand_", 0.88, "lowerarm_")):
                        p0, p1 = self.heads[a_ + s], self.heads[b_ + s]
                        self.arm_ring("armband", p0.lerp(p1, t), (p1 - p0).normalized(), 0.03, 0.006, m, 0.3, bone + s)
            elif k == "hand":
                self.hand_item(g["item"])
        b = self.spec.get("beard")
        if b and b.get("mesh"):  # CC0 strand-card beard meshes (MakeHuman community bodyparts05)
            for m in (b["mesh"] if isinstance(b["mesh"], (list, tuple)) else [b["mesh"]]):
                self.garment(dict(name=m, col=b["col"], cut=True, hide=False, ease=b.get("ease", 0.0), rough=0.7,
                                  pct=b.get("pct", 90), decimate=b.get("decimate", 1.0)))
        elif b:
            self.beard(b)
        for ob in list(self.parts):
            self.decimate(ob, self.PART_DECIMATE.get(ob.name.rsplit("_", 1)[0], 1.0))
        self.body_mesh()


# ------------------------------------------------------------------ animation retarget
def load_clips():
    """world-space rotations of the UAL skeleton per frame, as a delta from its rest pose (Blender axes).
    The library has no skin, so its glTF data is read directly."""
    raw = open(UAL, "rb").read()
    jl = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + jl])
    blob = raw[28 + jl:]
    nodes = j["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}

    def accessor(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        dt = {5126: np.float32, 5122: np.int16, 5120: np.int8, 5123: np.uint16, 5121: np.uint8}[a["componentType"]]
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = v.get("byteStride", 0) or n * dt().itemsize
        out = np.array([np.frombuffer(blob, dt, n, off + k * stride) for k in range(a["count"])], dtype=np.float64)
        if a.get("normalized"):
            out = out / np.iinfo(dt).max
        return out

    quat = lambda r: Quaternion((r[3], r[0], r[1], r[2]))
    conv = Quaternion((1, 0, 0), math.pi / 2)  # glTF Y-up -> Blender Z-up

    def world(i, pose, cache):
        if i not in cache:
            n = nodes[i]
            t = Vector(pose.get((i, "translation"), n.get("translation", (0, 0, 0))))
            r = quat(pose.get((i, "rotation"), n.get("rotation", (0, 0, 0, 1))))
            if i in parent:
                pt, pr = world(parent[i], pose, cache)
                cache[i] = (pt + pr @ t, pr @ r)
            else:
                cache[i] = (t, r)
        return cache[i]

    ids = {n["name"].lower(): i for i, n in enumerate(nodes) if n.get("name")}
    rest_cache = {}
    rest = {k: world(i, {}, rest_cache) for k, i in ids.items()}
    data = {"rest_heads": {k: conv @ t for k, (t, _) in rest.items()}, "clips": {}}
    anims = {a["name"]: a for a in j["animations"]}
    for out, src in CLIPS.items():
        a = anims[src]
        chans = []
        for c in a["channels"]:
            if c["target"]["path"] == "scale":
                continue
            s = a["samplers"][c["sampler"]]
            chans.append(((c["target"]["node"], c["target"]["path"]), accessor(s["input"])[:, 0], accessor(s["output"])))
        end = max(times[-1] for _, times, _ in chans)
        frames = []
        for f in range(int(round(end * 30)) + 1):
            tm = f / 30
            pose = {}
            for key, times, vals in chans:
                k = int(np.searchsorted(times, tm, side="right")) - 1
                k = max(0, min(k, len(times) - 1))
                v = vals[k]
                if k + 1 < len(times) and tm > times[k]:
                    u = (tm - times[k]) / (times[k + 1] - times[k])
                    n_ = vals[k + 1]
                    if key[1] == "rotation" and np.dot(v, n_) < 0:
                        n_ = -n_
                    v = v * (1 - u) + n_ * u
                    if key[1] == "rotation":
                        v = v / np.linalg.norm(v)
                pose[key] = tuple(float(x) for x in v)
            cache = {}
            d = {}
            for k, i in ids.items():
                q = world(i, pose, cache)[1] @ rest[k][1].inverted()
                d[k] = conv @ q @ conv.inverted()
            d["_pelvis"] = conv @ (world(ids["pelvis"], pose, cache)[0] - rest["pelvis"][0])
            frames.append(d)
        data["clips"][out] = frames
    return data


CHILD = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01", "neck_01": "head",
         "clavicle": "upperarm", "upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01", "thigh": "calf", "calf": "foot",
         "foot": "ball", "thumb_01": "thumb_02", "thumb_02": "thumb_03", "index_01": "index_02", "index_02": "index_03",
         "middle_01": "middle_02", "middle_02": "middle_03", "ring_01": "ring_02", "ring_02": "ring_03", "pinky_01": "pinky_02", "pinky_02": "pinky_03"}


def child_of(k):
    if k in CHILD:
        return CHILD[k]
    base, side = k[:-2], k[-2:]
    if base in CHILD:
        return CHILD[base] + side
    return None


def bake(char, clips):
    arm = char.arm
    bones = arm.data.bones
    order = []

    def walk(b):
        order.append(b)
        for c in b.children:
            walk(c)
    walk([b for b in bones if b.parent is None][0])
    sh = clips["rest_heads"]
    rest = {b.name: b.matrix_local.to_quaternion() for b in bones}
    align = {}
    for b in bones:
        k = b.name.lower()
        ch = child_of(k)
        if ch and ch in sh and k in sh and k.split("_")[0] in ("upperarm", "lowerarm", "clavicle", "hand", "thigh", "calf", "thumb", "index", "middle", "ring", "pinky"):
            src = (sh[ch] - sh[k]).normalized()
            tgt = (char.heads[next(n for n in char.heads if n.lower() == ch)] - char.heads[b.name]).normalized()
            align[b.name] = tgt.rotation_difference(src)
    for b in bones:  # finger tips: follow their parent's alignment
        if b.name not in align and b.name[:-4] in ("thumb", "index", "middle", "ring", "pinky") and b.parent and b.parent.name in align:
            align[b.name] = align[b.parent.name]
    ratio = char.heads["pelvis"].z / sh["pelvis"].z
    stoop = math.radians(char.spec["body"].get("stoop", 0.0))
    lean = {"spine_01": 0.35, "spine_02": 0.35, "spine_03": 0.3}
    arm.animation_data_create()
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    for name, frames in clips["clips"].items():
        act = bpy.data.actions.new(name)
        arm.animation_data.action = act
        series = {b.name: [] for b in order}
        locs = []
        for fr in frames:
            world = {}
            for b in order:
                k = b.name.lower()
                if k in fr and b.name.lower() != "root":
                    q = fr[k] @ align.get(b.name, Quaternion()) @ rest[b.name]
                else:
                    q = (world[b.parent.name] @ rest[b.parent.name].inverted() @ rest[b.name]) if b.parent else rest[b.name]
                if b.name in ("neck_01", "head") and "Sitting" not in name:  # the clips bow the head: lift the gaze
                    q = Quaternion((1, 0, 0), math.radians(-6 if b.name == "neck_01" else -11)) @ q
                if stoop and "Sprint" not in name:
                    acc = 0.0
                    p = b
                    while p:
                        acc += lean.get(p.name, 0.0)
                        p = p.parent
                    if b.name in ("neck_01", "head"):
                        acc *= 0.35  # keep the eyes up
                    if b.name.startswith(("upperarm", "lowerarm", "hand", "clavicle")):
                        acc *= 0.4
                    q = Quaternion((1, 0, 0), stoop * acc) @ q
                world[b.name] = q
                local_rest = (rest[b.parent.name].inverted() @ rest[b.name]) if b.parent else rest[b.name]
                parent_pose = world[b.parent.name] if b.parent else Quaternion()
                basis = (parent_pose @ local_rest).inverted() @ q
                prev = series[b.name][-1] if series[b.name] else None
                if prev is not None:
                    basis.make_compatible(prev)
                series[b.name].append(basis)
                if b.name == "pelvis":
                    delta = fr["_pelvis"] * ratio
                    locs.append((parent_pose @ local_rest).inverted() @ delta)
        for bname, qs in series.items():
            for ax in range(4):
                fc = act.fcurves.new('pose.bones["%s"].rotation_quaternion' % bname, index=ax, action_group=bname)
                fc.keyframe_points.add(len(qs))
                fc.keyframe_points.foreach_set("co", [v for i, q in enumerate(qs) for v in (i, q[ax])])
                fc.update()
        for ax in range(3):
            fc = act.fcurves.new('pose.bones["pelvis"].location', index=ax, action_group="pelvis")
            fc.keyframe_points.add(len(locs))
            fc.keyframe_points.foreach_set("co", [v for i, q in enumerate(locs) for v in (i, q[ax])])
            fc.update()
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, act)
        arm.animation_data.action = None


# ------------------------------------------------------------------ export
def export(char):
    per = {}
    for o in char.parts:
        k = o.name.rsplit("_", 1)[0]
        per[k] = per.get(k, 0) + sum(len(p.vertices) - 2 for p in o.data.polygons)
    tris = sum(per.values())
    print("PARTS", char.id, sorted(per.items(), key=lambda kv: -kv[1])[:8])
    # join per character: one skinned mesh, one surface per material
    bpy.ops.object.select_all(action="DESELECT")
    for o in char.parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = char.parts[-1]
    bpy.ops.object.join()
    bpy.context.view_layer.objects.active.name = "Cast"
    path = os.path.join(OUT, char.id + ".gltf")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", export_texture_dir="tex", export_keep_originals=True,
                              export_animation_mode="NLA_TRACKS", export_anim_slide_to_zero=True, export_force_sampling=True,
                              export_optimize_animation_size=True, export_def_bones=False, export_yup=True)
    d = json.load(open(path))
    for m in d.get("materials", []):
        n = m["name"]
        if n in TINTS:
            pbr = m.setdefault("pbrMetallicRoughness", {})
            pbr["baseColorFactor"] = TINTS[n] + [1.0]
        m["doubleSided"] = True
        if n in CUTOUT:
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = 0.25 if "eye_" in n else 0.4
        else:
            m.pop("alphaMode", None)
    for im in d.get("images", []):  # keep_originals writes relative paths: make them tex/<file>
        im["uri"] = "tex/" + os.path.basename(im["uri"].replace("%20", " "))
    json.dump(d, open(path, "w"), separators=(",", ":"))
    return tris


def fix_imports():
    """3D textures need mipmaps and VRAM compression; a headless import does not switch them on by itself."""
    for name in os.listdir(TEX):
        if name.endswith(".import"):
            p = os.path.join(TEX, name)
            s = open(p, encoding="utf-8").read()
            s = s.replace("mipmaps/generate=false", "mipmaps/generate=true").replace("compress/mode=0", "compress/mode=2")
            s = s.replace("detect_3d/compress_to=1", "detect_3d/compress_to=0")
            open(p, "w", encoding="utf-8", newline="\n").write(s)


def main():
    clips = load_clips()
    report_path = os.path.join(OUT, "cast_report.json")
    report = json.load(open(report_path)) if os.path.exists(report_path) else {}
    for cid, spec in CAST.items():
        if ONLY and cid not in ONLY and spec["era"] not in ONLY:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = 30
        MATS.clear()
        TINTS.clear()
        CUTOUT.clear()
        ch = Char(cid, spec)
        ch.build()
        bake(ch, clips)
        tris = export(ch)
        report[cid] = {"tris": tris, "height_m": round(ch.top, 3), "eye_m": round(ch.eye_z, 3)}
        print("BUILT", cid, report[cid])
    json.dump(report, open(report_path, "w"), indent=1, sort_keys=True)
    fix_imports()  # applies to textures Godot has already seen: run, import, run again for new ones


main()
