"""V12.4: models and textures for Fatimid al-Qahira: houses with mashrabiya, arches, court, dock (all made by us).

  blender -b -P tools/blender/make_fatimid.py

Writes game/assets/3d/props/fatimid/*.glb plus textures in tex/. As in make_prehistoric.py the GLBs
carry only material NAMES; game/scripts/world3d/pre_props.gd gives them their surfaces.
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
import make_pharaonic as ph  # noqa: E402  (block, cloth, jar)

mp.OUT = os.path.join(mp.ROOT, "game", "assets", "3d", "props", "fatimid")
mp.TEX = os.path.join(mp.OUT, "tex")
TAU = math.tau
Mesh = mp.Mesh
block, cloth, jar = ph.block, ph.cloth, ph.jar


def textures():
    os.makedirs(mp.TEX, exist_ok=True)
    rng = np.random.default_rng(41)
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(float)
    grain = mp._vnoise(rng, s, 96, 96) * 0.6 + mp._vnoise(rng, s, 220, 220) * 0.4
    blot = mp._vnoise(rng, s, 6, 6)

    # irregular flagstones: tileable cellular pattern, dark joints, every stone its own tone
    n = 8
    cell = s / n
    pts = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1) + 0.15 + rng.random((n, n, 2)) * 0.7) * cell
    tone = rng.random((n, n))
    best = np.full((s, s), 1e9)
    second = np.full((s, s), 1e9)
    value = np.zeros((s, s))
    for j in range(n):
        for i in range(n):
            dx = np.abs(xx - pts[j, i, 0])
            dy = np.abs(yy - pts[j, i, 1])
            d = np.hypot(np.minimum(dx, s - dx), np.minimum(dy, s - dy))
            closer = d < best
            second = np.where(closer, best, np.minimum(second, d))
            value = np.where(closer, tone[j, i], value)
            best = np.minimum(best, d)
    joint = np.clip((second - best) / 7.0, 0, 1)
    stone = (value * 0.5 + blot * 0.25 + grain * 0.3) * (0.35 + 0.65 * joint)
    mp._save("paving", mp._tint(stone, (96, 80, 58), (214, 194, 156)))

    # turned-wood lattice (mashrabiya): diagonal bars and beads, gaps transparent
    p = 64.0
    d1 = np.abs(((xx + yy) % p) - p / 2)
    d2 = np.abs(((xx - yy) % p) - p / 2)
    bead = np.hypot((xx % (p / 2)) - p / 4, (yy % (p / 2)) - p / 4)
    bars = (d1 < 6) | (d2 < 6) | ((bead < 7) & (((xx // (p / 2)) + (yy // (p / 2))) % 2 == 0))
    frame = ((xx % 256) < 14) | ((yy % 256) < 14)
    img = mp._tint(grain * 0.6 + blot * 0.4, (70, 40, 20), (168, 112, 62))
    img[..., 3] = (bars | frame).astype(float)
    mp._save("lattice", img)


# ---------------------------------------------------------------- helpers

def arch_z(x, w, spring):
    """Height of a pointed (two-centre) arch of span w at offset x."""
    c = w * 0.22
    r = w / 2 + c
    return spring + math.sqrt(max(r * r - (min(abs(x), w / 2) + c) ** 2, 0.0))


def arch_wall(mb, cx, y, width, height, span, spring, thick, mat, trim="limestone", z0=0.0, back=None):
    """A wall slab pierced by a pointed arch, with a raised voussoir band. `back` fills the recess."""
    hw = span / 2
    xs = [-width / 2] + [-hw + span * i / 16 for i in range(17)] + [width / 2]
    y0, y1 = y - thick / 2, y + thick / 2
    for a, b in zip(xs, xs[1:]):
        inside = -hw - 1e-6 <= a and b <= hw + 1e-6
        za = z0 + (arch_z(a, span, spring) if inside else 0.0)
        zb = z0 + (arch_z(b, span, spring) if inside else 0.0)
        top = z0 + height
        for yy in (y0, y1):
            mb.face([(cx + a, yy, za), (cx + b, yy, zb), (cx + b, yy, top), (cx + a, yy, top)], mat)
        mb.face([(cx + a, y0, top), (cx + b, y0, top), (cx + b, y1, top), (cx + a, y1, top)], mat)
        if inside:
            mb.face([(cx + a, y0, za), (cx + b, y0, zb), (cx + b, y1, zb), (cx + a, y1, za)], trim)
            for k in (1.0,):
                mb.face([(cx + a, y0 - 0.04, za), (cx + b, y0 - 0.04, zb), (cx + b, y0 - 0.04, zb + 0.32 * k),
                         (cx + a, y0 - 0.04, za + 0.32 * k)], trim if int((a + hw) / span * 16) % 2 else "brick")
    for s in (-1, 1):
        x = cx + s * hw
        mb.face([(x, y0, z0), (x, y1, z0), (x, y1, z0 + spring), (x, y0, z0 + spring)], trim)
        x = cx + s * width / 2
        mb.face([(x, y0, z0), (x, y1, z0), (x, y1, z0 + height), (x, y0, z0 + height)], mat)
    if back:
        mb.face([(cx - hw, y1 - 0.05, z0), (cx + hw, y1 - 0.05, z0), (cx + hw, y1 - 0.05, z0 + spring + span * 0.75),
                 (cx - hw, y1 - 0.05, z0 + spring + span * 0.75)], back)


def column(mb, x, y, h, rad=0.22):
    block(mb, (x, y, -0.05), (rad * 3, rad * 3, 0.3), "limestone_dark")
    ph.lathe(mb, (x, y, 0.2), [(rad, 0), (rad * 0.86, h - 0.55), (rad * 1.15, h - 0.5), (rad * 1.5, h - 0.3)], "limestone", seg=12)
    block(mb, (x, y, h - 0.12), (rad * 3.2, rad * 3.2, 0.16), "limestone")


def merlons(mb, x0, x1, y, z, mat="limestone"):
    """Stepped crenellations along a roof edge."""
    n = max(1, int((x1 - x0) / 0.7))
    step = (x1 - x0) / n
    for i in range(n):
        x = x0 + step * (i + 0.5)
        for k, w in enumerate((0.8, 0.55, 0.28)):
            block(mb, (x, y, z + k * 0.17), (step * w, 0.22, 0.17), mat)


def mashrabiya(mb, x, front, z, w, h):
    """A projecting turned-wood window bay on carved brackets with its own little roof."""
    depth = 0.75
    y = front - depth
    block(mb, (x, front - 0.03, z + 0.1), (w - 0.2, 0.06, h - 0.2), "dark")
    for zz, t, grow in ((z - 0.18, 0.2, 0.12), (z + h, 0.14, 0.2), (z + h + 0.14, 0.1, 0.34), (z + h * 0.34, 0.07, 0.04)):
        block(mb, (x, front - depth / 2, zz), (w + grow, depth + grow / 2, t), "wood_dark")
    mb.face([(x - w / 2, y, z), (x + w / 2, y, z), (x + w / 2, y, z + h), (x - w / 2, y, z + h)], "lattice",
            [(0, 0), (w, 0), (w, h), (0, h)])
    for s in (-1, 1):
        xs = x + s * w / 2
        mb.face([(xs, y, z), (xs, front, z), (xs, front, z + h), (xs, y, z + h)], "lattice",
                [(0, 0), (depth, 0), (depth, h), (0, h)])
        for xx, yy in ((xs, y), (x + s * w / 6, y)):
            block(mb, (xx, yy, z), (0.08, 0.08, h), "wood_dark")
    for s in (-0.36, 0.0, 0.36):
        for k in range(3):
            block(mb, (x + s * w, front - 0.12 - k * 0.09, z - 0.62 + k * 0.15), (0.14, 0.24 + k * 0.18, 0.15), "wood_dark")


def window(mb, x, front, z, w=0.7, h=1.1):
    block(mb, (x, front - 0.01, z), (w, 0.04, h), "dark")
    mb.face([(x - w / 2, front - 0.05, z), (x + w / 2, front - 0.05, z), (x + w / 2, front - 0.05, z + h), (x - w / 2, front - 0.05, z + h)],
            "lattice", [(0, 0), (w, 0), (w, h), (0, h)])
    block(mb, (x, front - 0.1, z - 0.12), (w + 0.24, 0.2, 0.12), "limestone")
    block(mb, (x, front - 0.1, z + h), (w + 0.24, 0.2, 0.16), "wood_dark")


# ---------------------------------------------------------------- models

def house(name, w, d, floors, wall, seed, shop=False):
    """A tall Cairene house: stone ground floor, jettied plaster upper floors, mashrabiya, parapet."""
    r = random.Random(seed)
    mb = Mesh()
    g = 3.1
    front = -d / 2
    block(mb, (0, 0.25, -0.1), (w, d - 0.5, g + 0.1), "limestone")
    if shop:
        for s in (-1, 1):
            x = s * w * 0.24
            arch_wall(mb, x, front + 0.15, w * 0.47, g, w * 0.34, 1.5, 0.3, "limestone", back="dark")
            block(mb, (x, front - 0.15, -0.05), (w * 0.34, 0.55, 0.75), "wood_dark")
            for i in range(3):
                jar(mb, x - 0.5 + i * 0.5, front - 0.15, 0.55, r)
                mb.v[-1].z += 0.0
            cloth(mb, [(x - w * 0.2, front - 1.25, 2.35), (x + w * 0.2, front - 1.25, 2.35), (x + w * 0.2, front, 2.85),
                       (x - w * 0.2, front, 2.85)], 0.1, "cloth_red" if (seed + s) % 3 else "cloth_teal")
            for sx in (-1, 1):
                mb.tube([(x + sx * w * 0.2, front - 1.25, 2.35), (x + sx * w * 0.2, front, 1.9)], [0.035, 0.035], "wood_dark", seg=5)
    else:
        arch_wall(mb, -w * 0.18, front + 0.15, w * 0.62, g, 1.5, 1.7, 0.3, "limestone", back="wood_dark")
        block(mb, (w * 0.31, front + 0.15, 0), (w * 0.36, 0.3, g), "limestone")
        block(mb, (-w * 0.18, front - 0.3, -0.08), (2.0, 0.7, 0.22), "limestone_dark")
        window(mb, w * 0.31, front, 1.5)
    z = g
    for f in range(floors - 1):
        h = 2.8
        out = 0.12 * (f + 1)
        block(mb, (0, 0, z), (w + out, d + out, 0.22), "wood_dark")
        for i in range(int(w / 0.6)):
            block(mb, (-w / 2 + 0.3 + i * 0.6, front - out / 2 - 0.1, z - 0.16), (0.14, 0.3, 0.16), "wood_dark")
        block(mb, (0, -out / 2, z + 0.22), (w, d - 0.001 + out * 0.0, h - 0.22), wall)
        y = front - out / 2
        if f == 0:
            mw = min(2.3, w * 0.45)
            bx = (-1 if seed % 2 else 1) * w * 0.18
            mashrabiya(mb, bx, y, z + 0.8, mw, 1.65)
            window(mb, -bx * 1.7, y, z + 1.1)
        else:
            for i in range(3):
                window(mb, (i - 1) * w * 0.3, y, z + 0.9 + r.uniform(-0.05, 0.05), 0.62, 1.15)
        z += h
    block(mb, (0, 0, z), (w + 0.4, d + 0.4, 0.2), "limestone_dark")
    for y in (-d / 2 - 0.05, d / 2 + 0.05):
        merlons(mb, -w / 2, w / 2, y, z + 0.2, wall)
    for x in (-w / 2, w / 2):
        block(mb, (x, 0, z + 0.2), (0.22, d, 0.34), wall)
    # roof life: a wind catcher or a water jar, and side windows so no wall is blank
    if seed % 2:
        block(mb, (w * 0.2, d * 0.12, z + 0.2), (1.3, 1.1, 1.2), wall)
        block(mb, (w * 0.2, d * 0.12 - 0.58, z + 0.55), (0.9, 0.06, 0.7), "dark")
        block(mb, (w * 0.2, d * 0.12, z + 1.4), (1.6, 1.4, 0.14), "wood_dark", top=0.7)
    else:
        jar(mb, -w * 0.2, 0.0, 1.0, r)
        mb.v[-1].z += 0.0
    for s in (-1, 1):
        for f in range(floors):
            x = s * (w / 2 + 0.02)
            zz = 1.4 + f * 2.9
            block(mb, (x, r.uniform(-0.2, 0.2) * d, zz), (0.05, 0.6, 0.9), "dark")
            block(mb, (x, 0, zz + 0.9), (0.14, 0.8, 0.12), "wood_dark")
    mb.export(name)


def gate():
    """A city street gate: two stone towers, a tall pointed arch, inscription band and open leaves."""
    mb = Mesh()
    arch_wall(mb, 0, 0, 6.0, 6.4, 3.8, 2.9, 1.5, "limestone")
    for s in (-1, 1):
        x = s * 4.0
        block(mb, (x, 0, -0.1), (2.2, 2.3, 8.2), "limestone", top=0.95)
        block(mb, (x, 0, 8.1), (2.4, 2.5, 0.25), "limestone_dark")
        merlons(mb, x - 1.15, x + 1.15, -1.15, 8.35)
        merlons(mb, x - 1.15, x + 1.15, 1.15, 8.35)
        for z in (2.6, 5.2):
            block(mb, (x, -1.13, z), (0.3, 0.1, 1.0), "dark")
        leaf_x = s * 1.8
        block(mb, (leaf_x, 1.5, 0), (0.18, 1.7, 3.3), "wood_dark")
        for z in (0.5, 1.6, 2.7):
            block(mb, (leaf_x - s * 0.11, 1.5, z), (0.05, 1.7, 0.1), "copper")
    block(mb, (0, -0.8, 5.55), (5.8, 0.1, 0.5), "cloth_teal")
    block(mb, (0, -0.83, 5.5), (5.8, 0.1, 0.06), "paint_gold")
    block(mb, (0, -0.83, 6.04), (5.8, 0.1, 0.06), "paint_gold")
    block(mb, (0, 0, 6.4), (6.0, 1.8, 0.22), "limestone_dark")
    merlons(mb, -2.9, 2.9, -0.78, 6.62)
    mb.export("gate")


def arcade():
    """Three bays of a courtyard arcade (9 m): columns, pointed arches, back wall, roof and crenels."""
    mb = Mesh()
    for i in range(3):
        arch_wall(mb, -3.0 + i * 3.0, 0, 3.0, 2.2, 2.5, 0.1, 0.45, "plaster_white", z0=2.9)
    for i in range(4):
        column(mb, -4.5 + i * 3.0, 0, 3.0)
    block(mb, (0, 2.4, -0.1), (9.0, 0.35, 5.2), "plaster_ochre")
    for i in range(3):
        x = -3.0 + i * 3.0
        window(mb, x, 2.22, 1.1, 1.1, 1.7)
    block(mb, (0, 1.2, 5.1), (9.1, 2.9, 0.25), "wood_dark")
    for i in range(14):
        block(mb, (-4.3 + i * 0.66, 1.1, 4.94), (0.14, 2.6, 0.16), "wood_dark")
    block(mb, (0, -0.1, 5.35), (9.1, 0.6, 0.18), "limestone")
    merlons(mb, -4.5, 4.5, -0.2, 5.53)
    mb.export("arcade")


def iwan():
    """The qadi's seat: a tall arched hall front with a lattice screen, inscription and lamps."""
    mb = Mesh()
    arch_wall(mb, 0, 0, 9.0, 8.2, 5.2, 3.4, 0.8, "limestone")
    block(mb, (0, 2.6, -0.1), (6.4, 0.35, 8.2), "plaster_white")
    for s in (-1, 1):
        block(mb, (s * 3.1, 1.4, -0.1), (0.3, 2.4, 7.4), "plaster_white")
        column(mb, s * 2.85, -0.55, 3.5, 0.2)
        arch_wall(mb, s * 3.65, -0.45, 1.4, 3.4, 0.8, 1.9, 0.12, "plaster_ochre", back="dark")
    mb.face([(-2.2, 2.4, 1.6), (2.2, 2.4, 1.6), (2.2, 2.4, 4.4), (-2.2, 2.4, 4.4)], "lattice", [(0, 0), (4.4, 0), (4.4, 2.8), (0, 2.8)])
    block(mb, (0, 2.45, 1.45), (4.7, 0.12, 0.18), "wood_dark")
    block(mb, (0, 2.45, 4.4), (4.7, 0.12, 0.18), "wood_dark")
    block(mb, (0, -0.45, 6.9), (8.6, 0.1, 0.6), "cloth_teal")
    for z in (6.84, 7.5):
        block(mb, (0, -0.48, z), (8.6, 0.1, 0.07), "paint_gold")
    for i in range(22):
        block(mb, (-4.1 + i * 0.39, -0.52, 7.06 + (i % 3) * 0.05), (0.22, 0.03, 0.1 + (i % 2) * 0.16), "paint_gold")
    block(mb, (0, 0, 8.2), (9.3, 1.2, 0.25), "limestone_dark")
    merlons(mb, -4.5, 4.5, -0.45, 8.45)
    block(mb, (0, 1.3, -0.05), (5.8, 2.4, 0.35), "limestone")
    cloth(mb, [(-2.0, 0.4, 0.33), (2.0, 0.4, 0.33), (2.0, 2.2, 0.33), (-2.0, 2.2, 0.33)], 0.0, "cloth_red")
    mb.export("iwan")


def souk_roof():
    """Strips of cloth slung across a market lane on ropes between two posts (span 10 m along X)."""
    r = random.Random(61)
    mb = Mesh()
    for x in (-5.0, 5.0):
        for y in (-1.6, 1.6):
            mb.tube([(x, y, -0.1), (x, y, 4.5)], [0.09, 0.07], "wood_dark", seg=7)
    for y in (-1.6, 1.6):
        mb.tube([(-5.0, y, 4.45), (0, y, 4.1), (5.0, y, 4.45)], [0.025] * 3, "rope", seg=4, caps=False)
    for i, mat in enumerate(("cloth_linen", "cloth_red", "cloth_linen", "cloth_teal", "cloth_gold")):
        x = -4.0 + i * 2.0 + r.uniform(-0.2, 0.2)
        cloth(mb, [(x - 0.55, -1.7, 4.22), (x + 0.55, -1.7, 4.22), (x + 0.55, 1.7, 4.22), (x - 0.55, 1.7, 4.22)], 0.35, mat)
    mb.export("souk_roof")


def lantern_post():
    mb = Mesh()
    mb.tube([(0, 0, -0.1), (0, 0, 2.9)], [0.09, 0.065], "wood_dark", seg=8)
    mb.tube([(0, 0, 2.75), (0.55, 0, 2.95)], [0.035, 0.035], "wood_dark", seg=5)
    ph.lathe(mb, (0.55, 0, 2.35), [(0.03, 0), (0.14, 0.1), (0.17, 0.3), (0.11, 0.42)], "glow", seg=8, smooth=False)
    ph.lathe(mb, (0.55, 0, 2.76), [(0.19, 0), (0.07, 0.12), (0.02, 0.2)], "copper", seg=8)
    mb.export("lantern_post")


def paving():
    """A 4 x 4 m patch of flagstones; the texture repeats in world space so patches join."""
    mb = Mesh()
    mb.face([(-2, -2, 0.025), (2, -2, 0.025), (2, 2, 0.025), (-2, 2, 0.025)], "paving")
    mb.export("paving")


def felucca():
    """A Nile felucca: planked hull, short mast, long slanting yard and a full lateen sail. Long axis X."""
    r = random.Random(71)
    mb = Mesh()
    n = 24

    def ring(t):
        x = (t - 0.5) * 8.6
        w = max(0.06, math.sin(t * math.pi) ** 0.55) * 1.2
        lift = abs(t - 0.5) ** 3 * 6.0
        return [Vector((x, math.cos(math.pi * k / 12) * w, 0.9 + lift - math.sin(math.pi * k / 12) * (0.35 + w * 0.5))) for k in range(13)]

    rows = [ring(j / n) for j in range(n + 1)]
    mb.grid(rows, "plank", closed=False, uscale=3.0, vscale=6.0)
    for j in range(n):
        mb.face([rows[j][0], rows[j + 1][0], rows[j + 1][12], rows[j][12]], "wood_dark")
    for k in (0, 12):
        mb.tube([rows[j][k] + Vector((0, 0, 0.06)) for j in range(n + 1)], [0.09] * (n + 1), "cloth_teal", seg=7)
    mb.tube([(0.5, 0, 0.7), (0.5, 0, 4.4)], [0.13, 0.09], "wood_dark", seg=8)
    low, high, clew = Vector((3.6, 0.1, 1.7)), Vector((-2.6, 0.1, 8.0)), Vector((-3.4, 0.5, 1.7))
    mb.tube([low, high], [0.07, 0.04], "wood_dark", seg=6)
    mb.tube([(0.5, 0, 1.55), clew], [0.05, 0.05], "wood_dark", seg=5)
    sail = []
    for j in range(11):
        t = j / 10
        a, b = low.lerp(high, t), clew.lerp(high, t)
        sail.append([a.lerp(b, i / 10) + Vector((0, 0.65 * math.sin(i / 10 * math.pi) * (1 - t) ** 0.5, 0)) for i in range(11)])
    mb.grid(sail, "cloth_linen", closed=False, uscale=2.0, vscale=3.0)
    for i in range(4):
        jar(mb, -1.6 + r.uniform(-0.4, 0.4), -0.4 + i * 0.26, 0.85, r)
        mb.v[-1].z += 0.0
    block(mb, (2.0, 0, 0.55), (1.1, 1.0, 0.55), "sack", top=0.8, jitter=0.07, r=r)
    mb.export("felucca")


def main():
    os.makedirs(mp.OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    textures()
    house("house_a", 6.0, 5.0, 3, "plaster_white", 1)
    house("house_b", 5.0, 4.6, 2, "plaster_ochre", 2)
    house("house_c", 6.4, 4.8, 3, "plaster_rose", 3, shop=True)
    house("house_d", 4.4, 4.4, 3, "plaster_ochre", 4)
    house("house_e", 5.6, 4.6, 2, "plaster_white", 5, shop=True)
    gate()
    arcade()
    iwan()
    souk_roof()
    lantern_post()
    paving()
    felucca()


if __name__ == "__main__":
    main()
