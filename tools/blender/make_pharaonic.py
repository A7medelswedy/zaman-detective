"""V12.4: models and textures for the Old Kingdom workers' camp, temple and dock (all made by us).

  blender -b -P tools/blender/make_pharaonic.py

Writes game/assets/3d/props/pharaonic/*.glb plus tileable textures in tex/. As in make_prehistoric.py,
the GLBs carry only material NAMES; game/scripts/world3d/pre_props.gd gives them their surfaces.
Blender is Z-up; a model's front (-Y here) becomes +Z in Godot.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_prehistoric as mp  # noqa: E402  (shared mesh builder)

mp.OUT = os.path.join(mp.ROOT, "game", "assets", "3d", "props", "pharaonic")
mp.TEX = os.path.join(mp.OUT, "tex")
TAU = math.tau
Mesh = mp.Mesh


# ---------------------------------------------------------------- textures

def _courses(rng, size, rows, per_row, mortar, jitter):
    """Running-bond blocks: returns brightness 0..1, dark in the joints."""
    out = np.zeros((size, size))
    h = size // rows
    w = size // per_row
    for j in range(rows):
        shift = (w // 2) * (j % 2) + int(rng.integers(-jitter, jitter + 1))
        x = (np.arange(size) + shift) % size
        tone = rng.random(per_row) * 0.5 + 0.35
        row = tone[(x // w) % per_row]
        row = np.where(x % w < mortar, 0.08, row)
        out[j * h:(j + 1) * h, :] = row
        out[j * h:j * h + mortar, :] = 0.08
    return out


def textures():
    os.makedirs(mp.TEX, exist_ok=True)
    rng = np.random.default_rng(23)
    s = 512
    grain = mp._vnoise(rng, s, 96, 96) * 0.6 + mp._vnoise(rng, s, 220, 220) * 0.4
    blot = mp._vnoise(rng, s, 7, 7)

    brick = _courses(rng, s, 16, 8, 4, 10) * 0.55 + grain * 0.3 + blot * 0.25
    mp._save("mudbrick", mp._tint(brick, (84, 56, 36), (184, 138, 94)))
    stone = _courses(rng, s, 8, 4, 3, 24) * 0.4 + grain * 0.3 + blot * 0.35
    mp._save("limestone", mp._tint(stone, (138, 112, 76), (240, 222, 178)))
    plaster = blot * 0.5 + mp._vnoise(rng, s, 28, 28) * 0.3 + grain * 0.2
    mp._save("plaster", mp._tint((plaster - 0.5) * 1.5 + 0.5, (150, 110, 74), (212, 174, 126)))
    cloth = mp._vnoise(rng, s, 256, 8) * 0.35 + mp._vnoise(rng, s, 8, 256) * 0.35 + blot * 0.3
    mp._save("linen", mp._tint(cloth, (184, 166, 126), (248, 238, 208)))
    mat = ((np.arange(s) // 16)[:, None] + (np.arange(s) // 64)[None, :]) % 2
    mp._save("reedmat", mp._tint(mat * 0.4 + mp._vnoise(rng, s, 6, 160) * 0.6, (112, 84, 40), (214, 180, 108)))

    # painted band: coloured bars, sun discs, lotus triangles and a column of simple signs
    yy, xx = np.mgrid[0:s, 0:s].astype(float)
    img = np.zeros((s, s, 3))
    img[:] = np.array((222, 196, 142)) / 255.0
    blue, red, teal, gold, ink = [np.array(c) / 255.0 for c in
                                  ((38, 78, 150), (158, 62, 38), (34, 140, 128), (212, 160, 46), (58, 40, 28))]
    for y0, y1, col in ((0, 26, blue), (26, 40, gold), (40, 52, red), (460, 472, red), (472, 486, gold), (486, 512, blue)):
        img[y0:y1] = col
    for i in range(8):
        cx = i * 64 + 32
        img[(np.hypot(xx - cx, yy - 100) < 20)] = red
        tri = (yy > 360) & (yy < 440) & (np.abs(xx - cx) < (440 - yy) * 0.36)   # lotus
        img[tri] = teal if i % 2 else blue
    r = random.Random(5)
    for i in range(16):
        for j in range(5):
            cx, cy = i * 32 + 16, 160 + j * 40
            k = r.randrange(4)
            if k == 0:
                m = np.hypot((xx - cx) / 9.0, (yy - cy) / 5.0) < 1
            elif k == 1:
                m = (np.abs(xx - cx) < 3) & (np.abs(yy - cy) < 14)
            elif k == 2:
                m = (np.abs(yy - cy - 6 * np.sin((xx - cx) / 4.0)) < 2.5) & (np.abs(xx - cx) < 11)
            else:
                m = (yy > cy - 11) & (yy < cy + 11) & (np.abs(xx - cx) < (yy - cy + 11) * 0.4)
            img[m] = ink
    img *= (0.82 + grain * 0.36)[..., None]
    # row 0 of a Blender image is its BOTTOM; the design is symmetric enough to keep as is
    mp._save("frieze", np.dstack([np.clip(img, 0, 1), np.ones((s, s))]))


# ---------------------------------------------------------------- helpers

def block(mb, centre, size, mat, top=1.0, jitter=0.0, r=None, yaw=0.0):
    """A box standing on centre.z whose top is scaled by `top` (battered walls, dressed stones)."""
    cx, cy, cz = centre
    w, d, h = size[0] / 2, size[1] / 2, size[2]
    c, s = math.cos(yaw), math.sin(yaw)
    pts = []
    for z, k in ((0.0, 1.0), (h, top)):
        for x, y in ((-w, -d), (w, -d), (w, d), (-w, d)):
            jx = r.uniform(-jitter, jitter) if r else 0.0
            jy = r.uniform(-jitter, jitter) if r else 0.0
            lx, ly = x * k + jx, y * k + jy
            pts.append(Vector((cx + lx * c - ly * s, cy + lx * s + ly * c, cz + z)))
    for f in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)):
        mb.face([pts[i] for i in f], mat)


def lathe(mb, centre, profile, mat, seg=16, smooth=True):
    """profile = [(radius, z), ...] turned around the vertical axis."""
    c = Vector(centre)
    rows = [[c + Vector((math.cos(i / seg * TAU) * rad, math.sin(i / seg * TAU) * rad, z)) for i in range(seg)]
            for rad, z in profile]
    mb.grid(rows, mat, smooth=smooth, uscale=2.0)


def cloth(mb, corners, sag, mat, nx=10, ny=8):
    """A sagging sheet between four corners (front-left, front-right, back-right, back-left)."""
    a, b, c, d = [Vector(p) for p in corners]
    rows = []
    for j in range(ny + 1):
        v = j / ny
        row = []
        for i in range(nx + 1):
            u = i / nx
            p = a.lerp(b, u).lerp(d.lerp(c, u), v)
            p.z -= sag * math.sin(u * math.pi) * math.sin(v * math.pi) - 0.025 * math.sin(u * 19) * math.sin(v * math.pi)
            row.append(p)
        rows.append(row)
    mb.grid(rows, mat, closed=False, uscale=2.0, vscale=2.0)


def jar(mb, x, y, s, r, mat="terracotta"):
    prof = [(0.05, 0), (0.2, 0.08), (0.3, 0.3), (0.28, 0.52), (0.14, 0.68), (0.12, 0.76), (0.17, 0.8), (0.11, 0.8), (0.09, 0.7)]
    lathe(mb, (x, y, -0.02), [(a * s, b * s) for a, b in prof], mat)


# ---------------------------------------------------------------- models

def house(name, w, d, h, seed, stairs):
    """A flat-roofed mudbrick house: battered walls, parapet, palm beams, door, slit windows, awning."""
    r = random.Random(seed)
    mb = Mesh()
    wall = "mudbrick" if seed % 2 else "plaster"
    block(mb, (0, 0, -0.1), (w + 0.3, d + 0.3, 0.45), "mudbrick", top=0.97)
    block(mb, (0, 0, 0.3), (w, d, h), wall, top=0.93)
    zr = 0.3 + h
    tw, td = w * 0.93, d * 0.93
    for x, y, sx, sy in ((0, -td / 2 + 0.12, tw, 0.24), (0, td / 2 - 0.12, tw, 0.24),
                         (-tw / 2 + 0.12, 0, 0.24, td - 0.48), (tw / 2 - 0.12, 0, 0.24, td - 0.48)):
        block(mb, (x, y, zr), (sx, sy, 0.38), "mudbrick", jitter=0.02, r=r)
    n = int(w / 0.55)
    for i in range(n):   # roof beam ends poking through the front wall
        x = -tw / 2 + 0.35 + i * (tw - 0.7) / max(n - 1, 1)
        mb.tube([(x, -td / 2 + 0.1, zr - 0.18), (x, -td / 2 - 0.22, zr - 0.18)], [0.07, 0.065], "bark", seg=7, cap_mat="wood")
    front = -d / 2 * 0.965
    block(mb, (-w * 0.14, front - 0.04, 0.3), (1.0, 0.14, 1.85), "dark")
    for sx in (-0.58, 0.58):
        block(mb, (-w * 0.14 + sx, front - 0.07, 0.3), (0.16, 0.2, 1.9), "limestone")
    block(mb, (-w * 0.14, front - 0.08, 2.18), (1.5, 0.24, 0.2), "limestone")
    block(mb, (-w * 0.14, front - 0.35, -0.05), (1.4, 0.55, 0.28), "limestone", jitter=0.03, r=r)
    for x in (w * 0.2, w * 0.34):
        block(mb, (x, front - 0.02 + 0.01, h * 0.68), (0.16, 0.14, 0.55), "dark")
    # reed awning on two poles beside the door
    ax0, ax1 = w * 0.04, w * 0.46
    for x in (ax0, ax1):
        mb.tube([(x, front - 1.45, -0.1), (x, front - 1.45, 1.9)], [0.07, 0.055], "bark", seg=7)
    cloth(mb, [(ax0 - 0.1, front - 1.6, 1.9), (ax1 + 0.1, front - 1.6, 1.9), (ax1 + 0.1, front, 2.25), (ax0 - 0.1, front, 2.25)],
          0.07, "reedmat")
    jar(mb, w * 0.38, front - 0.5, 1.0, r)
    jar(mb, w * 0.2, front - 0.4, 0.7, r)
    if stairs:
        for i in range(9):
            block(mb, (-w / 2 - 0.45, d / 2 - 0.3 - i * 0.34, -0.1), (0.8, 0.36, (9 - i) * (zr + 0.1) / 9), "mudbrick", jitter=0.015, r=r)
    for x, y in ((w * 0.2, 0.3), (-w * 0.2, d * 0.15)):
        jar(mb, x, y, 0.8, r)
        mb.v[-1].z += 0.0
    mb.export(name)


def pyramid_rising():
    """An unfinished pyramid: stepped courses of blocks, a broken working top and a supply ramp."""
    r = random.Random(9)
    mb = Mesh()
    base, full, courses, built = 56.0, 36.0, 24, 19
    ch = full / courses
    for k in range(built):
        side = base * (1 - k / courses)
        block(mb, (0, 0, k * ch - 0.1), (side, side, ch * 0.55), "limestone", top=0.998)
        # the visible edge of each course is a row of separate, uneven blocks
        n = max(4, int(side / 2.3))
        step = side / n
        for i in range(n):
            if k >= built - 3 and r.random() < 0.35:
                continue
            o = -side / 2 + step * (i + 0.5)
            e = side / 2 - 0.55
            for x, y, sx, sy in ((o, -e, step * 0.95, 1.2), (e, o, 1.2, step * 0.95), (o, e, step * 0.95, 1.2), (-e, o, 1.2, step * 0.95)):
                block(mb, (x + r.uniform(-0.1, 0.1), y + r.uniform(-0.1, 0.1), k * ch), (sx, sy, ch * r.uniform(0.9, 1.0)),
                      "limestone" if r.random() < 0.8 else "limestone_dark")
    top = base * (1 - built / courses)
    for i in range(22):
        block(mb, (r.uniform(-0.4, 0.4) * top, r.uniform(-0.4, 0.4) * top, built * ch - 0.2), (1.8, 1.2, r.uniform(0.7, 1.5)),
              "limestone", jitter=0.08, r=r, yaw=r.random())
    # mudbrick supply ramp against the front face, with a timber sled-way
    z1 = ch * 12
    y0, y1 = -base / 2 - 24.0, -base / 2 * (1 - 12 / courses)
    for x0, x1, mat in ((-3.4, 3.4, "mudbrick"),):
        a, b = Vector((x0, y0, 0)), Vector((x1, y0, 0))
        c, d = Vector((x1, y1, z1)), Vector((x0, y1, z1))
        e, f = Vector((x0, y1, 0)), Vector((x1, y1, 0))
        mb.face([a, b, c, d], mat)
        mb.face([a, d, e], mat)
        mb.face([b, f, c], mat)
    slope = (z1 / (y1 - y0))
    for i in range(18):
        y = y0 + (i + 0.5) / 18 * (y1 - y0)
        block(mb, (0, y, (y - y0) * slope), (6.0, 0.35, 0.3), "wood")
    for x in (-2.0, 1.2):
        y = y0 + (0.35 if x < 0 else 0.68) * (y1 - y0)
        block(mb, (x, y, (y - y0) * slope + 0.3), (2.0, 1.6, 1.4), "limestone")
    for x in (-18.0, -14.5, -11.0):   # timber scaffolding on one corner
        mb.tube([(x, -base / 2 - 0.6, 0), (x, -base / 2 - 0.2 + 1.0, 9.0)], [0.16, 0.12], "bark", seg=6)
    for z in (2.8, 5.6, 8.4):
        mb.tube([(-18.5, -base / 2 - 0.6 + z * 0.11, z), (-10.5, -base / 2 - 0.6 + z * 0.11, z)], [0.1, 0.1], "bark", seg=5)
    mb.export("pyramid_rising")


def awning():
    """Open work shelter: four poles, sagging linen roof, tie ropes."""
    mb = Mesh()
    hw, hd = 2.4, 1.7
    for x, y, h in ((-hw, -hd, 2.35), (hw, -hd, 2.35), (hw, hd, 2.8), (-hw, hd, 2.8)):
        mb.tube([(x, y, -0.15), (x, y, h)], [0.085, 0.07], "bark", seg=8, cap_mat="wood")
        mb.tube([(x, y, h - 0.05), (x * 1.45, y * 1.55, 0.0)], [0.012, 0.012], "rope", seg=4, caps=False)
    cloth(mb, [(-hw, -hd, 2.36), (hw, -hd, 2.36), (hw, hd, 2.81), (-hw, hd, 2.81)], 0.22, "linen")
    for z0, z1, col in ((2.2, 2.37, "linen"), (2.15, 2.2, "paint_red")):   # a short hem along the front
        mb.face([(-hw, -hd - 0.01, z0), (hw, -hd - 0.01, z0), (hw, -hd - 0.01, z1), (-hw, -hd - 0.01, z1)], col)
    mb.export("awning")


def pavilion():
    """The scribe's tent: ridge-roofed linen pavilion open to the front."""
    mb = Mesh()
    w, d, he, hr = 3.4, 2.5, 2.3, 3.4
    for x in (-w, 0, w):
        for y, h in ((-d, he), (d, he)):
            if x == 0 and y < 0:
                continue
            mb.tube([(x, y, -0.15), (x, y, h)], [0.08, 0.065], "bark", seg=8, cap_mat="wood")
    for x in (-w, w):
        mb.tube([(x, 0, -0.15), (x, 0, hr)], [0.09, 0.07], "bark", seg=8)
    mb.tube([(-w - 0.2, 0, hr), (w + 0.2, 0, hr)], [0.06, 0.06], "bark", seg=6, cap_mat="wood")
    for s in (-1, 1):
        cloth(mb, [(-w, s * d, he), (w, s * d, he), (w, 0, hr), (-w, 0, hr)], 0.1, "linen")
    cloth(mb, [(-w, d, 0.05), (w, d, 0.05), (w, d, he), (-w, d, he)], 0.0, "linen")
    for x in (-w, w):
        cloth(mb, [(x, -d * 0.2, 0.05), (x, d, 0.05), (x, d, he), (x, -d * 0.2, he)], 0.0, "linen")
        mb.face([(x, -d, he), (x, d, he), (x, 0, hr)], "linen")
    for z0, z1, col in ((-0.2, 0.02, "linen"), (-0.27, -0.2, "paint_blue"), (-0.32, -0.27, "paint_gold")):   # painted hem
        mb.face([(-w, -d - 0.02, he + z0), (w, -d - 0.02, he + z0), (w, -d - 0.02, he + z1), (-w, -d - 0.02, he + z1)], col)
    cloth(mb, [(-w + 0.3, -d + 0.4, 0.03), (w - 0.3, -d + 0.4, 0.03), (w - 0.3, d - 0.2, 0.03), (-w + 0.3, d - 0.2, 0.03)], 0.0, "reedmat")
    mb.export("pavilion")


def sledge():
    """A stone block on its wooden sledge, roped, with hauling lines and rollers."""
    r = random.Random(2)
    mb = Mesh()
    for y in (-0.55, 0.55):
        mb.tube([(-1.65, y, 0.45), (-1.35, y, 0.14), (1.4, y, 0.14)], [0.09, 0.12, 0.12], "wood", seg=8)
    for x in (-1.0, -0.2, 0.6, 1.25):
        block(mb, (x, 0, 0.2), (0.22, 1.35, 0.12), "wood")
    block(mb, (0.15, 0, 0.32), (1.9, 1.05, 0.85), "limestone", jitter=0.035, r=r)
    for x in (-0.35, 0.7):
        loop = [(x, -0.6, 0.25), (x, -0.56, 1.2), (x, 0.56, 1.2), (x, 0.6, 0.25)]
        mb.tube(loop, [0.03] * 4, "rope", seg=5, caps=False)
    for y in (-0.55, 0.55):
        mb.tube([(-1.5, y, 0.35), (-2.4, y * 1.2, 0.05), (-3.6, y * 0.5, 0.04)], [0.032] * 3, "rope", seg=5)
    for x in (1.9, 2.35):
        mb.tube([(x, -0.8, 0.1), (x + 0.1, 0.8, 0.1)], [0.1, 0.1], "bark", seg=8, cap_mat="wood")
    mb.export("sledge")


def blocks():
    """Stacked dressed blocks with chips and a mason's mallet and chisels."""
    r = random.Random(14)
    mb = Mesh()
    for x, y, z, yaw in ((-0.8, 0.1, 0, 0.05), (0.55, -0.05, 0, -0.08), (1.9, 0.25, 0, 0.3), (-0.15, 0.05, 0.7, 0.12), (1.0, 0.1, 0.7, -0.05)):
        block(mb, (x, y, z - 0.04), (1.25, 0.9, 0.72), "limestone", jitter=0.03, r=r, yaw=yaw)
    for i in range(40):
        a, d = r.random() * TAU, 0.9 + r.random() * 1.6
        s = r.uniform(0.04, 0.13)
        mb.rock((math.cos(a) * d, math.sin(a) * d * 0.7, s * 0.4), (s, s * 0.8, s * 0.55), i, "limestone", sub=0)
    mb.tube([(-0.35, -0.78, 0.07), (0.1, -0.9, 0.07)], [0.03, 0.03], "wood", seg=6)
    lathe(mb, (0.16, -0.92, 0.0), [(0.02, 0.0), (0.11, 0.03), (0.13, 0.17), (0.09, 0.22), (0.02, 0.23)], "wood", seg=10)
    for i in range(3):
        mb.tube([(0.6 + i * 0.13, -0.8, 0.04), (0.65 + i * 0.13, -1.12, 0.04)], [0.022, 0.012], "copper", seg=5)
    mb.export("blocks")


def bricks():
    """Mudbricks drying in rows, with the wooden mould and a mixing pile."""
    r = random.Random(6)
    mb = Mesh()
    for i in range(7):
        for j in range(4):
            if r.random() < 0.08:
                continue
            block(mb, (-1.5 + i * 0.5, -0.6 + j * 0.34, -0.01), (0.4, 0.22, 0.14), "mudbrick", jitter=0.012, r=r, yaw=r.uniform(-0.08, 0.08))
    for k in range(3):
        for i in range(4 - k):
            block(mb, (2.4, -0.6 + i * 0.4 + k * 0.2, k * 0.14), (0.24, 0.38, 0.14), "mudbrick", jitter=0.012, r=r)
    mb.rock((-2.4, 0.3, 0.1), (0.7, 0.6, 0.35), 3, "mud", sub=3, rough=0.12)
    for x, y, sx, sy in ((0, -1.1, 0.52, 0.05), (0, -0.88, 0.52, 0.05), (-0.25, -0.99, 0.05, 0.27), (0.25, -0.99, 0.05, 0.27)):
        block(mb, (x, y, 0), (sx, sy, 0.12), "wood")
    mb.export("bricks")


def jar_stand():
    """Tall water and beer jars in a wooden rack, a few leaning."""
    r = random.Random(8)
    mb = Mesh()
    for x in (-1.1, 1.1):
        for y in (-0.3, 0.3):
            mb.tube([(x, y, -0.1), (x, y, 0.6)], [0.05, 0.045], "bark", seg=6, cap_mat="wood")
    for y in (-0.3, 0.3):
        mb.tube([(-1.2, y, 0.5), (1.2, y, 0.5)], [0.045, 0.045], "wood", seg=6)
    for i in range(4):
        jar(mb, -0.78 + i * 0.52, 0.0, r.uniform(0.95, 1.2), r)
    jar(mb, 1.5, -0.4, 0.85, r)
    jar(mb, -1.55, -0.2, 0.65, r, "terracotta_dark")
    mb.export("jar_stand")


def oven():
    """Clay bread oven with a dark mouth, bread moulds and flat loaves."""
    r = random.Random(16)
    mb = Mesh()
    lathe(mb, (0, 0, -0.05), [(0.85, 0), (0.88, 0.35), (0.7, 0.85), (0.4, 1.12), (0.18, 1.2), (0.12, 1.16)], "plaster", seg=20)
    lathe(mb, (0, -0.78, 0.05), [(0.28, 0), (0.28, 0.16), (0.2, 0.34), (0.02, 0.42)], "dark", seg=12)
    for i in range(4):
        lathe(mb, (1.25 + (i % 2) * 0.3, -0.3 + i * 0.24, -0.02), [(0.1, 0), (0.15, 0.2), (0.17, 0.22), (0.13, 0.2), (0.02, 0.08)], "terracotta", seg=12)
    block(mb, (-1.35, -0.2, 0), (0.8, 0.55, 0.22), "limestone", jitter=0.02, r=r)
    for i in range(4):
        lathe(mb, (-1.55 + (i % 2) * 0.34, -0.3 + (i // 2) * 0.24, 0.22), [(0.12, 0), (0.13, 0.04), (0.07, 0.08), (0.01, 0.09)], "bread", seg=10)
    mb.export("oven")


def mat_seat():
    """A woven mat with a low block-and-slat stool, instead of a bare log."""
    mb = Mesh()
    cloth(mb, [(-0.85, -0.6, 0.025), (0.85, -0.6, 0.025), (0.85, 0.6, 0.025), (-0.85, 0.6, 0.025)], 0.0, "reedmat")
    for x in (-0.35, 0.35):
        for y in (0.05, 0.4):
            mb.tube([(x * 1.08, y, 0.0), (x, y, 0.3)], [0.04, 0.035], "wood", seg=6)
    cloth(mb, [(-0.42, 0.0, 0.33), (0.42, 0.0, 0.33), (0.42, 0.45, 0.33), (-0.42, 0.45, 0.33)], 0.05, "linen")
    for y in (0.02, 0.43):
        mb.tube([(-0.44, y, 0.31), (0.44, y, 0.31)], [0.035, 0.035], "wood", seg=6)
    mb.export("mat_seat")


def sacks():
    """Tied linen grain sacks, slumped, with a spill of grain."""
    r = random.Random(19)
    mb = Mesh()
    for i, (x, y, s) in enumerate(((0, 0, 1.0), (0.65, 0.15, 0.9), (0.25, -0.55, 0.8), (-0.55, -0.15, 0.75))):
        prof = [(0.12, 0), (0.34, 0.06), (0.38, 0.24), (0.3, 0.46), (0.14, 0.6), (0.08, 0.64), (0.16, 0.74), (0.03, 0.72)]
        seg = 14
        rows = [[Vector((x + math.cos(k / seg * TAU) * a * s * r.uniform(0.9, 1.1), y + math.sin(k / seg * TAU) * a * s * r.uniform(0.9, 1.1),
                         b * s - 0.02)) for k in range(seg)] for a, b in prof]
        mb.grid(rows, "sack", uscale=2.0)
        mb.tube([(x + math.cos(k / 10 * TAU) * 0.095 * s, y + math.sin(k / 10 * TAU) * 0.095 * s, 0.63 * s) for k in range(11)],
                [0.018] * 11, "rope", seg=4, caps=False)
    mb.rock((-0.2, -0.7, 0.0), (0.4, 0.3, 0.1), 4, "grain", sub=3, rough=0.05)
    mb.export("sacks")


def temple_wall():
    """One bay of temple wall (6 m): battered limestone, painted register, torus roll and cavetto cornice."""
    mb = Mesh()
    block(mb, (0, 0, -0.1), (6.0, 1.1, 6.1), "limestone")
    for y in (-0.57, 0.57):
        mb.face([(-3.0, y, 1.0), (3.0, y, 1.0), (3.0, y, 3.4), (-3.0, y, 3.4)], "frieze",
                [(0, 0), (2, 0), (2, 1), (0, 1)])
        mb.face([(-3.0, y, 0.0), (3.0, y, 0.0), (3.0, y, 0.45), (-3.0, y, 0.45)], "paint_dark")
    mb.tube([(-3.0, -0.55, 6.0), (3.0, -0.55, 6.0)], [0.13, 0.13], "paint_gold", seg=10)
    mb.tube([(-3.0, 0.55, 6.0), (3.0, 0.55, 6.0)], [0.13, 0.13], "paint_gold", seg=10)
    rows = []
    for out, z in ((0.55, 6.05), (0.6, 6.4), (0.75, 6.72), (0.95, 6.9)):
        rows.append([Vector((-3.0, -out, z)), Vector((3.0, -out, z)), Vector((3.0, out, z)), Vector((-3.0, out, z))])
    mb.grid(rows, "limestone", smooth=False)
    for i in range(18):   # painted flutes of the cornice
        x = -2.9 + i * 0.34
        col = ("paint_blue", "paint_red", "paint_teal")[i % 3]
        for s in (-1, 1):
            mb.face([(x, s * 0.57, 6.1), (x + 0.18, s * 0.57, 6.1), (x + 0.18, s * 0.9, 6.86), (x, s * 0.9, 6.86)], col)
    block(mb, (0, 0, 6.9), (6.0, 1.9, 0.18), "limestone_dark")
    mb.export("temple_wall")


def pylon():
    """One tower of a temple gate, with flag mast and pennant."""
    mb = Mesh()
    block(mb, (0, 0, -0.1), (6.4, 3.0, 11.0), "limestone", top=0.78)
    for z in (1.2, 5.2):
        k = 1 - 0.22 * z / 11.0
        mb.face([(-2.6 * k, -1.52 * (1 - 0.22 * (z / 11)), z), (2.6 * k, -1.52 * (1 - 0.22 * (z / 11)), z),
                 (2.6 * k * 0.93, -1.52 * (1 - 0.22 * ((z + 3) / 11)), z + 3), (-2.6 * k * 0.93, -1.52 * (1 - 0.22 * ((z + 3) / 11)), z + 3)],
                "frieze", [(0, 0), (2, 0), (2, 1), (0, 1)])
    block(mb, (0, 0, 10.9), (5.2, 2.6, 0.35), "paint_gold", top=1.08)
    block(mb, (0, 0, 11.25), (5.7, 2.9, 0.25), "limestone_dark")
    mb.tube([(0, -1.9, -0.1), (0, -1.45, 14.0)], [0.14, 0.07], "bark", seg=8)
    cloth(mb, [(0.05, -1.45, 12.6), (1.7, -1.5, 12.9), (1.7, -1.5, 13.4), (0.05, -1.45, 13.9)], 0.0, "paint_red")
    mb.export("pylon")


def pier():
    """Weathered timber landing: uneven planks, side beams, lashed posts. Runs along -Y (into the river)."""
    r = random.Random(27)
    mb = Mesh()
    y = 3.4
    while y > -9.8:
        w = r.uniform(0.34, 0.52)
        block(mb, (r.uniform(-0.09, 0.09), y - w / 2, 0.02 + r.uniform(-0.012, 0.012)), (r.uniform(2.9, 3.25), w - 0.05, 0.1),
              "plank", jitter=0.016, r=r, yaw=r.uniform(-0.02, 0.02))
        y -= w
    for x in (-1.35, 1.35):
        mb.tube([(x, 3.4, -0.07), (x, -9.8, -0.07)], [0.11, 0.11], "bark", seg=7, cap_mat="wood")
    for py in (-1.0, -4.0, -7.0, -9.6):
        for x in (-1.62, 1.62):
            h = r.uniform(0.55, 0.95)
            mb.tube([(x, py, -2.2), (x + r.uniform(-0.05, 0.05), py, h)], [0.15, 0.12], "bark", seg=9, cap_mat="wood")
            for z in (0.02, 0.1, 0.18):
                mb.tube([(x + math.cos(i / 10 * TAU) * 0.15, py + math.sin(i / 10 * TAU) * 0.15, z) for i in range(11)],
                        [0.025] * 11, "rope", seg=4, caps=False)
    mb.export("pier")


def boat():
    """A Nile boat: curved hull with upswept stem and stern, deck, mast, square sail, steering oar. Long axis X."""
    r = random.Random(33)
    mb = Mesh()
    n = 24

    def ring(t):
        x = (t - 0.5) * 9.0
        w = max(0.07, math.sin(t * math.pi) ** 0.6) * 1.25
        lift = abs(t - 0.5) ** 3 * 14.0
        return [Vector((x, math.cos(math.pi * k / 12) * w, 0.85 + lift - math.sin(math.pi * k / 12) * (0.35 + w * 0.5))) for k in range(13)]

    rows = [ring(j / n) for j in range(n + 1)]
    mb.grid(rows, "plank", closed=False, uscale=3.0, vscale=6.0)
    for j in range(n):
        mb.face([rows[j][0], rows[j + 1][0], rows[j + 1][12], rows[j][12]], "wood")
    for k in (0, 12):
        mb.tube([rows[j][k] for j in range(n + 1)], [0.09] * (n + 1), "reedmat", seg=7)
    for end, s in ((rows[0], -1), (rows[n], 1)):   # papyrus-umbel stem and stern
        tip = end[6] + Vector((0, 0, 0.35))
        mb.tube([tip, tip + Vector((s * 0.35, 0, 0.55)), tip + Vector((s * 0.2, 0, 1.05))], [0.14, 0.09, 0.05], "reedmat", seg=8)
    mb.tube([(0.2, 0, 0.7), (0.2, 0, 6.2)], [0.11, 0.07], "bark", seg=8)
    for z, hw in ((5.9, 2.2), (2.6, 1.9)):
        mb.tube([(0.28, -hw, z), (0.28, hw, z)], [0.055, 0.055], "wood", seg=6, cap_mat="wood")
    cloth(mb, [(0.3, -1.9, 2.6), (0.3, 1.9, 2.6), (0.3, 2.2, 5.9), (0.3, -2.2, 5.9)], 0.0, "linen")
    for y in (-1.4, 0.0, 1.4):
        mb.tube([(0.2, 0, 6.15), (-3.4, y * 0.45, 1.5)], [0.012, 0.012], "rope", seg=4, caps=False)
    mb.tube([(-3.4, 0.6, 2.2), (-5.0, 1.15, -0.2)], [0.05, 0.05], "wood", seg=6)
    block(mb, (-5.05, 1.17, -0.65), (0.6, 0.08, 0.6), "wood")
    for i in range(5):
        jar(mb, -1.8 + r.uniform(-0.5, 0.5), -0.5 + i * 0.25, 0.9, r)
        mb.v[-1].z += 0.0
    block(mb, (1.9, 0, 0.55), (1.2, 1.1, 0.5), "sack", top=0.8, jitter=0.07, r=r)
    mb.export("boat")


def rubble():
    r = random.Random(41)
    mb = Mesh()
    for i in range(7):
        s = r.uniform(0.05, 0.17) if i else 0.24
        mb.rock((r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6), s * 0.2), (s, s * 0.85, s * 0.55), 70 + i, "limestone_dark", sub=1)
    mb.export("rubble")


def ramp():
    """Mudbrick hauling ramp rising toward +X, with a timber sled-way and rubble at its foot."""
    r = random.Random(52)
    mb = Mesh()
    x0, x1, hw, top = -12.0, 12.0, 3.5, 6.0
    a, b = Vector((x0, -hw, -0.1)), Vector((x0, hw, -0.1))
    c, d = Vector((x1, hw * 0.85, top)), Vector((x1, -hw * 0.85, top))
    e, f = Vector((x1, -hw, -0.1)), Vector((x1, hw, -0.1))
    for face in ((a, d, c, b), (a, e, d), (b, c, f), (e, f, c, d)):
        mb.face(list(face), "mudbrick")
    slope = (top + 0.1) / (x1 - x0)
    for i in range(26):
        x = x0 + 0.5 + i * 0.92
        z = -0.1 + (x - x0) * slope
        mb.tube([(x, -1.7, z + 0.07), (x, 1.7, z + 0.07)], [0.11, 0.11], "bark", seg=7, cap_mat="wood")
    for x in (-5.0, 3.0, 9.0):
        for s in (-1, 1):
            z = -0.1 + (x - x0) * slope
            mb.tube([(x, s * (hw + 0.35), -0.2), (x, s * hw * 0.9, z + 0.9)], [0.12, 0.09], "bark", seg=6, cap_mat="wood")
    x = 1.0
    z = -0.1 + (x - x0) * slope
    block(mb, (x, 0, z + 0.2), (1.8, 1.5, 1.1), "limestone", jitter=0.04, r=r)
    for s in (-0.5, 0.5):
        mb.tube([(x + 0.9, s, z + 0.8), (x + 5.5, s * 1.4, z + 5.5 * slope + 0.2)], [0.03, 0.03], "rope", seg=4)
    for i in range(30):
        s = r.uniform(0.1, 0.38)
        mb.rock((r.uniform(x0, x1), r.choice((-1, 1)) * r.uniform(hw + 0.2, hw + 1.8), s * 0.2), (s, s * 0.8, s * 0.6), i,
                "limestone_dark", sub=1)
    mb.export("ramp")


def main():
    os.makedirs(mp.OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    textures()
    house("house_a", 4.6, 3.8, 2.8, 1, True)
    house("house_b", 3.8, 3.4, 2.5, 2, False)
    pyramid_rising()
    awning()
    pavilion()
    sledge()
    blocks()
    bricks()
    jar_stand()
    oven()
    mat_seat()
    sacks()
    temple_wall()
    pylon()
    pier()
    boat()
    rubble()
    ramp()


if __name__ == "__main__":
    main()
