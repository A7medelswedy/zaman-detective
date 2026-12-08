"""V12.4: models and textures for the prehistoric camp (all made by us, no third-party data).

  blender -b -P tools/blender/make_prehistoric.py

Writes game/assets/3d/props/prehistoric/*.glb plus tileable textures in tex/. The GLBs carry no
images: each material slot is only a NAME, and game/scripts/world3d/pre_props.gd gives it a texture.
Blender is Z-up; a model's front (-Y here) becomes +Z in Godot.
"""
import math
import os
import random

import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "3d", "props", "prehistoric")
TEX = os.path.join(OUT, "tex")
TAU = math.tau


# ---------------------------------------------------------------- textures

def _save(name, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = np.clip(rgba, 0, 1).astype(np.float32).ravel()
    img.filepath_raw = os.path.join(TEX, name + ".png")
    img.file_format = "PNG"
    img.save()


def _vnoise(rng, size, cells_x, cells_y):
    """Tileable value noise."""
    g = rng.random((cells_y, cells_x))
    x = np.arange(size) * cells_x / size
    y = np.arange(size) * cells_y / size
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = g[np.ix_(yi % cells_y, xi % cells_x)]
    b = g[np.ix_(yi % cells_y, (xi + 1) % cells_x)]
    c = g[np.ix_((yi + 1) % cells_y, xi % cells_x)]
    d = g[np.ix_((yi + 1) % cells_y, (xi + 1) % cells_x)]
    top = a + (b - a) * fx
    bot = c + (d - c) * fx
    return top + (bot - top) * fy[:, None]


def _tint(v, dark, light):
    d, l = np.array(dark) / 255.0, np.array(light) / 255.0
    rgb = d + (l - d) * np.clip(v, 0, 1)[..., None]
    return np.dstack([rgb, np.ones(v.shape)])


def textures():
    os.makedirs(TEX, exist_ok=True)
    rng = np.random.default_rng(7)
    s = 512
    straw = _vnoise(rng, s, 170, 6) * 0.65 + _vnoise(rng, s, 64, 3) * 0.35
    rows = (np.arange(s) % 128) / 128.0               # layered courses of thatch
    straw = (straw - 0.5) * 1.7 + 0.5 - (rows[:, None] < 0.12) * 0.35 + rows[:, None] * 0.12
    _save("thatch", _tint(straw, (74, 55, 30), (206, 172, 106)))
    hide = _vnoise(rng, s, 6, 6) * 0.55 + _vnoise(rng, s, 24, 24) * 0.3 + _vnoise(rng, s, 200, 200) * 0.15
    _save("hide", _tint((hide - 0.5) * 1.8 + 0.5, (88, 58, 36), (176, 132, 88)))
    bark = _vnoise(rng, s, 48, 5) * 0.7 + _vnoise(rng, s, 128, 32) * 0.3
    _save("bark", _tint((bark - 0.5) * 2.0 + 0.5, (42, 30, 20), (128, 100, 72)))
    fibre = _vnoise(rng, s, 8, 128) * 0.5 + _vnoise(rng, s, 128, 8) * 0.5
    weave = ((np.arange(s) // 24)[:, None] + (np.arange(s) // 24)[None, :]) % 2
    _save("weave", _tint(fibre * 0.7 + weave * 0.35, (92, 66, 36), (200, 164, 100)))

    # leaf cluster card: many small leaflets on transparent ground
    n = 256
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    leaf = np.zeros((n, n, 4))
    leaf[..., :3] = np.array((92, 112, 44)) / 255.0
    r = random.Random(3)
    for _ in range(260):
        a, d = r.random() * TAU, math.sqrt(r.random()) * n * 0.42
        cx, cy = n / 2 + math.cos(a) * d, n / 2 + math.sin(a) * d
        t = r.random() * math.pi
        u = (xx - cx) * math.cos(t) + (yy - cy) * math.sin(t)
        v = -(xx - cx) * math.sin(t) + (yy - cy) * math.cos(t)
        m = (u / 13.0) ** 2 + (v / 5.0) ** 2 < 1.0
        k = r.random()
        leaf[m, :3] = (np.array((66, 90, 32)) * (1 - k) + np.array((150, 160, 72)) * k) / 255.0
        leaf[m, 3] = 1.0
    _save("leaves", leaf)


# ---------------------------------------------------------------- mesh building

class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.m, self.smooth = [], [], [], [], []
        self.mats = []

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def face(self, pts, mat, uvs=None, smooth=False):
        base = len(self.v)
        self.v.extend(Vector(p) for p in pts)
        self.f.append(list(range(base, base + len(pts))))
        if uvs is None:
            uvs = [(p[0] + p[1], p[2]) for p in pts]
        self.uv.append(uvs)
        self.m.append(self.mat(mat))
        self.smooth.append(smooth)

    def grid(self, rows, mat, closed=True, smooth=True, uscale=1.0, vscale=1.0, skip=None):
        """rows[j][i] are points; faces join consecutive rings."""
        n = len(rows[0])
        last = n if closed else n - 1
        for j in range(len(rows) - 1):
            for i in range(last):
                if skip and skip(i, j):
                    continue
                k = (i + 1) % n
                u0, u1 = i / last * uscale, (i + 1) / last * uscale
                v0, v1 = j / (len(rows) - 1) * vscale, (j + 1) / (len(rows) - 1) * vscale
                self.face([rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]], mat,
                          [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], smooth)

    def tube(self, path, radii, mat, seg=7, caps=True, cap_mat=None):
        rows = []
        for j, p in enumerate(path):
            p = Vector(p)
            d = (Vector(path[min(j + 1, len(path) - 1)]) - Vector(path[max(j - 1, 0)])).normalized()
            side = d.orthogonal().normalized() if abs(d.z) > 0.95 else d.cross(Vector((0, 0, 1))).normalized()
            up = side.cross(d).normalized()
            rows.append([p + (side * math.cos(i / seg * TAU) + up * math.sin(i / seg * TAU)) * radii[j] for i in range(seg)])
        length = sum((Vector(path[j + 1]) - Vector(path[j])).length for j in range(len(path) - 1))
        self.grid(rows, mat, vscale=max(length, 0.2))
        if caps:
            self.face(list(reversed(rows[0])), cap_mat or mat)
            self.face(rows[-1], cap_mat or mat)

    def card(self, centre, right, up, mat):
        c, r, u = Vector(centre), Vector(right), Vector(up)
        self.face([c - r - u, c + r - u, c + r + u, c - r + u], mat, [(0, 0), (1, 0), (1, 1), (0, 1)])

    def rock(self, centre, size, seed, mat="stone", sub=3, rough=0.28, flat_base=True):
        pts, faces = _ico(sub)
        off = Vector((seed * 3.1, seed * 1.7, seed * 5.3))
        out = []
        for p in pts:
            k = 1.0 + noise.noise(p * 1.4 + off) * rough * 1.8 + noise.noise(p * 4.0 + off) * rough * 0.5
            q = Vector((p.x * size[0], p.y * size[1], p.z * size[2])) * k
            if flat_base and q.z < -size[2] * 0.35:
                q.z = -size[2] * 0.35
            out.append(q + Vector(centre))
        for f in faces:
            self.face([out[i] for i in f], mat)

    def export(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        for mname in self.mats:
            m = bpy.data.materials.new(mname)
            m.use_nodes = True
            me.materials.append(m)
        uvl = me.uv_layers.new()
        li = 0
        for pi, poly in enumerate(me.polygons):
            poly.material_index = self.m[pi]
            poly.use_smooth = self.smooth[pi]
            for k in range(poly.loop_total):
                uvl.data[li].uv = self.uv[pi][k]
                li += 1
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        # weld the per-face vertices so smooth surfaces shade smoothly
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.002)
        bpy.ops.object.mode_set(mode="OBJECT")
        me.calc_loop_triangles()
        print("[model] %s tris=%d" % (name, len(me.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  export_image_format="NONE", export_animations=False)


def _ico(sub):
    t = (1 + 5 ** 0.5) / 2
    pts = [Vector(p).normalized() for p in ((-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
                                            (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1))]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6),
             (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        cache, nf = {}, []

        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in cache:
                cache[key] = len(pts)
                pts.append(((pts[a] + pts[b]) * 0.5).normalized())
            return cache[key]

        for a, b, c in faces:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = nf
    return pts, faces


def _pt(r, a, z, sx=1.0, sy=1.0):
    """Angle 0 faces the front (-Y)."""
    return Vector((math.sin(a) * r * sx, -math.cos(a) * r * sy, z))


# ---------------------------------------------------------------- models

def hut(name, mat, radius, height, sx, seed):
    """Round hut: a pole frame under overlapping courses of reed thatch (or stitched hides)."""
    r = random.Random(seed)
    mb = Mesh()
    seg, tiers = 44, 5 if mat == "thatch" else 3
    door = 0.40

    def prof(t):   # radius at height fraction t: a rounded beehive profile
        return radius * max(0.07, math.cos(t * math.pi / 2 * 0.96) ** 0.7)

    for k in range(tiers):
        t0, t1 = k / tiers, min(1.0, (k + 1.25) / tiers)
        rows = []
        for j in range(4):
            f = j / 3
            t = t0 + (t1 - t0) * f
            flare = (1 - f) * (0.15 if mat == "thatch" else 0.05)
            row = []
            for i in range(seg):
                a = i / seg * TAU
                rag = (r.uniform(-0.14, 0.04) if j == 0 and k > 0 else 0.0) * (1.0 if mat == "thatch" else 0.4)
                row.append(_pt((prof(t) + flare) * r.uniform(0.985, 1.02), a, t * height + rag, sx))
            rows.append(row)

        def skip(i, j, k=k, rows=rows):
            a = (i + 0.5) / seg * TAU
            a = a - TAU if a > math.pi else a
            return abs(a) < door and rows[j][i].z < height * 0.52

        mb.grid(rows, mat if mat == "thatch" or k % 2 == 0 else "hide_dark", uscale=6.0, vscale=0.5, skip=skip)
    # dark interior shell
    inner = [[_pt(prof(t) * 0.9, i / 24 * TAU, t * height * 0.96, sx) for i in range(24)] for t in (0.0, 0.3, 0.6, 0.9)]

    def in_door(i, j):
        a = (i + 0.5) / 24 * TAU
        a = a - TAU if a > math.pi else a
        return abs(a) < door and j < 2

    mb.grid(inner, "dark", skip=in_door)
    mb.face([_pt(radius * 0.9, i / 24 * TAU, 0.03, sx) for i in range(24)], "dark")
    # door posts, lintel, rope bands, poles crossing out of the top
    for s in (-1, 1):
        mb.tube([_pt(prof(0.0) + 0.1, s * door, 0, sx), _pt(prof(0.5) + 0.12, s * door, height * 0.52, sx)], [0.09, 0.075], "bark")
    mb.tube([_pt(prof(0.5) + 0.14, a, height * 0.53, sx) for a in (-door * 1.25, 0.0, door * 1.25)], [0.07] * 3, "bark")
    for t in (0.58, 0.8):
        ring = [_pt(prof(t) + 0.09, i / 28 * TAU, t * height + math.sin(i * 1.9) * 0.025, sx) for i in range(29)]
        mb.tube(ring, [0.028] * len(ring), "bark", seg=4, caps=False)
    for i in range(7):
        a = i / 7 * TAU + 0.2
        mb.tube([_pt(prof(0.86), a, height * 0.84, sx), _pt(0.34, a + math.pi, height + 0.5 + r.random() * 0.3, sx)], [0.05, 0.025], "bark", seg=5)
    # stones weighing the skirt
    for i in range(16):
        a = i / 16 * TAU + r.uniform(-0.1, 0.1)
        if abs(math.atan2(math.sin(a), math.cos(a))) < door + 0.15:
            continue
        mb.rock(_pt(radius + 0.16, a, 0.07, sx), (0.22, 0.2, 0.15), seed + i, sub=1)
    mb.export(name)


def cave():
    """A rock outcrop with a real recessed mouth, fallen blocks and red ochre hands beside it."""
    mb = Mesh()
    pts, faces = _ico(5)
    out, deep = [], []
    for p in pts:
        k = 1.0 + noise.noise(p * 1.3 + Vector((4, 2, 9))) * 0.42 + noise.noise(p * 3.5) * 0.16 + noise.noise(p * 9.0) * 0.05
        q = Vector((p.x * 7.2, p.y * 4.2, p.z * 5.6)) * k
        q.z = max(q.z, -0.6)
        d = math.hypot(q.x / 2.5, max(q.z, 0) / 3.1)
        inside = q.y < 0 and d < 1.0
        if inside:
            q.y += (1.0 - d ** 2) ** 0.35 * 5.2     # push the mouth deep into the rock
        deep.append(inside and d < 0.86)
        out.append(q)
    for f in faces:
        mb.face([out[i] for i in f], "dark" if sum(deep[i] for i in f) >= 2 else "stone")
    r = random.Random(11)
    for i, (x, y, s) in enumerate(((-7.4, -1.6, 2.0), (7.0, -1.2, 2.4), (-5.0, -4.0, 0.9), (4.4, -4.6, 0.7), (5.8, -3.6, 1.2),
                                   (-8.6, 1.4, 2.8), (8.4, 1.8, 1.8), (-3.4, -4.8, 0.45), (2.9, -5.2, 0.35))):
        mb.rock((x, y, s * 0.35), (s, s * 0.85, s * 0.8), 20 + i)
    # hand stencils: a palm and five fingers laid on the rock face
    me = bpy.data.meshes.new("probe")
    me.from_pydata(out, [], [list(f) for f in faces])
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [list(p.vertices) for p in me.polygons])

    def stencil(pts2d, hx, hz):
        proj = []
        for x, z in pts2d:
            hit = bvh.ray_cast(Vector((hx + x, -12.0, hz + z)), Vector((0, 1, 0)))
            if hit[0] is None:
                return
            proj.append(hit[0] + Vector((0, -0.05, 0)))
        mb.face(proj, "ochre")

    for hx, hz in ((-3.5, 1.7), (-4.2, 2.5), (-3.1, 2.9), (3.4, 2.0), (4.0, 2.8)):
        s = r.uniform(0.85, 1.1)
        stencil([(math.cos(i / 9 * TAU) * 0.15 * s, math.sin(i / 9 * TAU) * 0.18 * s) for i in range(9)], hx, hz)
        for ang, ln in ((2.55, 0.2), (1.95, 0.3), (1.57, 0.33), (1.2, 0.3), (0.45, 0.19)):
            dx, dz = math.cos(ang), math.sin(ang)
            a, b = 0.1 * s, (0.1 + ln) * s
            w = 0.033 * s
            stencil([(dx * a + dz * w, dz * a - dx * w), (dx * b + dz * w, dz * b - dx * w),
                     (dx * b - dz * w, dz * b + dx * w), (dx * a - dz * w, dz * a + dx * w)], hx, hz)
    mb.export("cave")


def rocks():
    for i, size in enumerate(((1.0, 0.85, 0.7), (0.9, 1.1, 0.55), (0.8, 0.7, 0.95))):
        mb = Mesh()
        mb.rock((0, 0, size[2] * 0.3), size, 40 + i, sub=3)
        mb.rock((size[0] * 0.9, -0.3, 0.1), (0.35, 0.3, 0.25), 50 + i, sub=2)
        mb.export("rock_%d" % i)
    mb = Mesh()
    mb.rock((0, 0, 1.5), (0.62, 0.4, 1.7), 77, sub=3, rough=0.2, flat_base=False)
    mb.rock((0.55, -0.25, 0.1), (0.3, 0.25, 0.2), 78, sub=1)
    mb.export("standing_stone")


def _leaf_pad(mb, r, centre, rx, rz, count, size):
    for _ in range(count):
        a, d = r.random() * TAU, math.sqrt(r.random())
        p = Vector(centre) + Vector((math.cos(a) * d * rx, math.sin(a) * d * rx, r.uniform(-rz, rz) + (1 - d) * rz))
        t = r.random() * TAU
        s = size * r.uniform(0.7, 1.25)
        right = Vector((math.cos(t), math.sin(t), r.uniform(-0.25, 0.25))) * s
        up = Vector((-math.sin(t), math.cos(t), r.uniform(-0.1, 0.6))) * s
        mb.card(p, right, up, "leaves")


def acacia(name, seed, height, spread):
    r = random.Random(seed)
    mb = Mesh()
    fork = Vector((r.uniform(-0.25, 0.25), r.uniform(-0.25, 0.25), height * 0.42))
    mb.tube([(0, 0, -0.2), (fork.x * 0.3, fork.y * 0.3, height * 0.22), fork], [0.3, 0.2, 0.17], "bark", seg=8)
    for i in range(5):
        a = i / 5 * TAU + r.uniform(-0.3, 0.3)
        d = spread * r.uniform(0.45, 0.8)
        tip = Vector((math.cos(a) * d, math.sin(a) * d, height * r.uniform(0.8, 1.0)))
        mid = fork.lerp(tip, 0.55) + Vector((0, 0, height * 0.06))
        mb.tube([fork, mid, tip], [0.13, 0.08, 0.035], "bark", seg=6, caps=False)
        _leaf_pad(mb, r, tip + Vector((0, 0, 0.15)), spread * 0.48, 0.22, 46, 0.34)
    _leaf_pad(mb, r, (0, 0, height * 1.04), spread * 0.6, 0.25, 60, 0.36)
    mb.export(name)


def shrub():
    r = random.Random(5)
    mb = Mesh()
    for i in range(5):
        a = i / 5 * TAU
        mb.tube([(0, 0, 0), (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.55)], [0.04, 0.015], "bark", seg=4, caps=False)
        _leaf_pad(mb, r, (math.cos(a) * 0.35, math.sin(a) * 0.35, 0.45), 0.45, 0.25, 18, 0.2)
    _leaf_pad(mb, r, (0, 0, 0.7), 0.4, 0.2, 18, 0.2)
    mb.export("shrub")


def _blade(mb, r, base, a, length, lean, width, mat):
    d = Vector((math.cos(a), math.sin(a), 0))
    side = Vector((-d.y, d.x, 0))
    prev = None
    for j in range(4):
        t = j / 3
        p = Vector(base) + d * (lean * t * t * length) + Vector((0, 0, length * (t - lean * 0.45 * t * t)))
        w = width * (1 - t * 0.92)
        cur = (p - side * w, p + side * w)
        if prev:
            mb.face([prev[0], prev[1], cur[1], cur[0]], mat,
                    [(0, (j - 1) / 3), (1, (j - 1) / 3), (1, t), (0, t)])
        prev = cur


def grass():
    for name, seed, n, ln in (("grass_tuft", 8, 18, 0.5), ("grass_tall", 9, 22, 0.85)):
        r = random.Random(seed)
        mb = Mesh()
        for i in range(n):
            a = r.random() * TAU
            base = (math.cos(a) * r.random() * 0.14, math.sin(a) * r.random() * 0.14, -0.02)
            _blade(mb, r, base, a + r.uniform(-0.5, 0.5), ln * r.uniform(0.55, 1.2), r.uniform(0.15, 0.7), 0.022,
                   "grass" if i % 3 else "grass_dry")
        mb.export(name)


def reeds():
    """Papyrus and reed clump: leaves at the foot, stems carrying feathery heads."""
    r = random.Random(12)
    mb = Mesh()
    for i in range(46):
        a = r.random() * TAU
        base = (math.cos(a) * r.random() * 0.5, math.sin(a) * r.random() * 0.5, -0.1)
        _blade(mb, r, base, a, r.uniform(0.8, 1.7), r.uniform(0.1, 0.55), 0.035, "reed" if i % 4 else "grass_dry")
    for i in range(9):
        a = r.random() * TAU
        base = Vector((math.cos(a) * r.random() * 0.42, math.sin(a) * r.random() * 0.42, -0.1))
        h = r.uniform(1.6, 2.5)
        top = base + Vector((math.cos(a) * h * 0.16, math.sin(a) * h * 0.16, h))
        mb.tube([base, base.lerp(top, 0.5) + Vector((0, 0, 0.08)), top], [0.025, 0.019, 0.012], "reed", seg=5, caps=False)
        for k in range(26):
            b = k / 26 * TAU
            _blade(mb, r, top, b, r.uniform(0.22, 0.4), r.uniform(0.5, 1.3), 0.006, "grass_dry")
    mb.export("reeds")


def log_seat():
    mb = Mesh()
    path = [(-0.85, 0.0, 0.25), (-0.3, 0.03, 0.26), (0.3, -0.02, 0.25), (0.85, 0.02, 0.25)]
    mb.tube(path, [0.25, 0.23, 0.24, 0.22], "bark", seg=12, cap_mat="wood")
    mb.tube([(0.2, 0, 0.35), (0.35, 0.15, 0.55)], [0.07, 0.04], "bark", seg=6, cap_mat="wood")
    mb.export("log_seat")


def campfire():
    r = random.Random(4)
    mb = Mesh()
    mb.face([_pt(0.95 * r.uniform(0.9, 1.1), i / 20 * TAU, 0.025) for i in range(20)], "ash")
    for i in range(13):
        a = i / 13 * TAU
        mb.rock(_pt(1.0, a, 0.08), (r.uniform(0.17, 0.25), r.uniform(0.15, 0.23), r.uniform(0.12, 0.2)), 60 + i, "stone_dark", sub=2)
    for i in range(7):
        a = i / 7 * TAU + 0.3
        mb.tube([_pt(0.82, a, 0.09), _pt(0.42, a, 0.2)], [0.09, 0.085], "bark", seg=8, cap_mat="wood")
        mb.tube([_pt(0.42, a, 0.2), _pt(0.04, a + 0.5, 0.52)], [0.085, 0.045], "char", seg=7)
    for i in range(16):
        mb.rock(_pt(r.random() * 0.4, r.random() * TAU, 0.06), (0.07, 0.06, 0.045), 90 + i, "ember", sub=0)
    mb.export("campfire")


def canoe():
    """A dugout: one hollowed trunk, pointed at both ends, with a paddle laid across."""
    mb = Mesh()
    n = 20

    def ring(t, scale, lift):
        x = (t - 0.5) * 4.4
        w = max(0.04, math.sin(t * math.pi) ** 0.55) * 0.52 * scale
        zc = 0.42 + abs(t - 0.5) ** 3 * 1.4
        return [Vector((x, math.cos(math.pi * k / 10) * w, zc - math.sin(math.pi * k / 10) * (w * 0.8) + lift)) for k in range(11)]

    outer = [ring(j / n, 1.0, 0.0) for j in range(n + 1)]
    inner = [ring(0.04 + 0.92 * j / n, 0.8, 0.0) for j in range(n + 1)]
    mb.grid(outer, "bark", closed=False, vscale=3.0)
    mb.grid(inner, "wood", closed=False, vscale=3.0)
    for j in range(n):
        for k in (0, 10):
            mb.face([outer[j][k], outer[j + 1][k], inner[j + 1][k], inner[j][k]], "wood")
    mb.tube([(-0.3, -0.75, 0.5), (0.45, 0.75, 0.5)], [0.035, 0.035], "wood", seg=6)
    mb.rock((0.55, 0.96, 0.5), (0.13, 0.28, 0.025), 5, "wood", sub=2, rough=0.05, flat_base=False)
    mb.export("canoe")


def _fish(mb, top, length, yaw):
    """A split fish hung by the tail, head down."""
    top = Vector(top)
    side = Vector((math.cos(yaw), math.sin(yaw), 0))
    rows = []
    for j, (t, w) in enumerate(((0.0, 0.012), (0.12, 0.03), (0.35, 0.095), (0.6, 0.12), (0.82, 0.085), (1.0, 0.012))):
        c = top + Vector((0, 0, -0.08 - t * length))
        nrm = Vector((-side.y, side.x, 0))
        rows.append([c + side * (math.cos(i / 8 * TAU) * w) + nrm * (math.sin(i / 8 * TAU) * w * 0.35) for i in range(8)])
    mb.grid(rows, "fish")
    t0 = top + Vector((0, 0, -0.1))
    for s in (-1, 1):
        mb.face([t0, top + side * (s * 0.09), top + side * (s * 0.02)], "fish")


def fish_rack():
    r = random.Random(21)
    mb = Mesh()
    for x in (-2.6, 0.0, 2.6):
        for y in (-0.7, 0.7):
            mb.tube([(x, y, -0.1), (x + r.uniform(-0.08, 0.08), y * 0.82, 2.25)], [0.09, 0.065], "bark", seg=7, cap_mat="wood")
            mb.tube([(x, y * 0.82 - 0.09, 2.08), (x, y * 0.82 + 0.09, 2.16)], [0.095, 0.095], "weave", seg=7)
    for y in (-0.57, 0.0, 0.57):
        z = 2.18 if y else 2.24
        mb.tube([(-3.0, y, z), (-1.0, y, z - 0.05), (1.2, y, z - 0.02), (3.0, y, z)], [0.05] * 4, "bark", seg=6, cap_mat="wood")
        x = -2.7
        while x < 2.75:
            _fish(mb, (x, y, z - 0.04), r.uniform(0.45, 0.68), r.uniform(-0.5, 0.5))
            x += r.uniform(0.28, 0.46)
    for x in (-2.6, 0.0, 2.6):
        mb.tube([(x, -0.57, 2.2), (x, 0.57, 2.2)], [0.045, 0.045], "bark", seg=5)
    mb.export("fish_rack")


def granary():
    """A coiled grass basket bin with a pointed lid."""
    mb = Mesh()
    z = 0.06
    for i in range(11):
        t = i / 10
        rad = 0.46 + math.sin(t * math.pi * 0.85) * 0.2
        ring = [_pt(rad, k / 20 * TAU, z) for k in range(21)]
        mb.tube(ring, [0.062] * 21, "weave", seg=6, caps=False)
        z += 0.1
    lid = [[_pt(rad, k / 20 * TAU, z + h) for k in range(20)] for rad, h in ((0.62, -0.04), (0.4, 0.2), (0.16, 0.38), (0.03, 0.46))]
    mb.grid(lid, "thatch", uscale=3.0)
    mb.export("granary")


def spear_stand():
    r = random.Random(31)
    mb = Mesh()
    for x in (-0.9, 0.9):
        mb.tube([(x, 0, -0.1), (x, 0, 1.15)], [0.075, 0.06], "bark")
        for s in (-1, 1):
            mb.tube([(x, 0, 1.1), (x + s * 0.12, 0, 1.38)], [0.045, 0.025], "bark", seg=5)
    mb.tube([(-1.1, 0, 1.2), (1.1, 0, 1.2)], [0.045, 0.045], "bark", seg=6)
    for i in range(6):
        x = -0.7 + i * 0.28
        a = Vector((x, -0.55, 0.0))
        b = Vector((x + r.uniform(-0.06, 0.06), 0.38, r.uniform(2.0, 2.3)))
        d = (b - a).normalized()
        mb.tube([a, b], [0.022, 0.018], "wood", seg=5)
        mb.tube([b - d * 0.08, b + d * 0.02], [0.032, 0.032], "weave", seg=6)
        mb.tube([b, b + d * 0.1, b + d * 0.26], [0.02, 0.055, 0.003], "flint", seg=4)
    mb.export("spear_stand")


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    textures()
    hut("hut_reed", "thatch", 2.5, 3.3, 1.05, 1)
    hut("hut_hide", "hide", 2.2, 2.8, 1.18, 2)
    cave()
    rocks()
    acacia("acacia_a", 2, 4.6, 3.0)
    acacia("acacia_b", 6, 3.4, 2.2)
    shrub()
    grass()
    reeds()
    log_seat()
    campfire()
    canoe()
    fish_rack()
    granary()
    spear_stand()


if __name__ == "__main__":
    main()
