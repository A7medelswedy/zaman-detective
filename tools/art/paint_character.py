"""Procedural painted character busts (transparent PNG, one fixed frame, one light direction).

Every character is a small spec (palette + parts). The same brush texture, rim light and outline
are applied to all of them so the cast looks like one hand. No AI service, no key, no cost.
usage: python3 tools/art/paint_character.py            (writes the style test sheet)
"""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 4            # supersampling
W = H = 512      # output frame; head centre sits at (256, 190) for every character

def _c(h): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def _shade(col, k): return tuple(max(0, min(255, int(v * k))) for v in col)

class Canvas:
    def __init__(self): self.im = Image.new("RGBA", (W*S, H*S), (0, 0, 0, 0)); self.d = ImageDraw.Draw(self.im)
    def poly(self, pts, fill, outline=None):
        pts = [(x*S, y*S) for x, y in pts]; self.d.polygon(pts, fill=fill + (255,))
        if outline: self.d.line(pts + [pts[0]], fill=outline + (255,), width=3*S, joint="curve")
    def ell(self, box, fill, outline=None):
        b = [v*S for v in box]; self.d.ellipse(b, fill=fill + (255,), outline=(outline + (255,)) if outline else None, width=3*S)
    def line(self, pts, col, w): self.d.line([(x*S, y*S) for x, y in pts], fill=col + (255,), width=int(w*S), joint="curve")

def paint(spec, afraid=False, seed=1):
    rnd = random.Random(seed)
    P = spec["pal"]; skin = _c(P["skin"]); ink = _c(P.get("ink", "#2a1a12"))
    cv = Canvas()
    # shoulders / garment
    g1, g2 = _c(P["cloth"]), _c(P["cloth2"])
    cv.poly([(60, 512), (80, 400), (150, 340), (256, 322), (362, 340), (432, 400), (452, 512)], g1, ink)
    cv.poly([(170, 512), (190, 380), (256, 350), (322, 380), (342, 512)], g2)
    if spec.get("collar"):
        cv.poly([(190, 345), (256, 392), (322, 345), (300, 330), (256, 352), (212, 330)], _c(spec["collar"]), ink)
    if spec.get("sash"):
        cv.line([(110, 400), (400, 512)], _c(spec["sash"]), 18)
    # neck
    cv.poly([(222, 270), (290, 270), (298, 340), (256, 362), (214, 340)], _shade(skin, .86), ink)
    # hair behind / headwear back
    hair = _c(P["hair"]) if "hair" in P else None
    if spec.get("hair_style") in ("long",) and hair: cv.poly([(150, 150), (362, 150), (385, 330), (130, 330)], hair, ink)
    # ears + head
    cv.ell((150, 170, 180, 220), _shade(skin, .92), ink); cv.ell((332, 170, 362, 220), _shade(skin, .92), ink)
    cv.ell((160, 95, 352, 300), skin, ink)
    # beard
    if spec.get("beard"):
        cv.poly([(166, 215), (346, 215), (338, 270), (300, 305), (256, 316), (212, 305), (174, 270)], _c(spec["beard"]), ink)
        cv.poly([(226, 252), (286, 252), (270, 266), (242, 266)], _shade(skin, .8))
    # headwear / hair on top
    hs = spec.get("hair_style")
    if hs == "short" and hair: cv.poly([(160, 170), (170, 110), (256, 78), (342, 110), (352, 170), (330, 140), (256, 122), (182, 140)], hair, ink)
    if hs == "long" and hair: cv.poly([(158, 175), (166, 100), (256, 72), (346, 100), (354, 175), (330, 130), (256, 112), (182, 130)], hair, ink)
    if spec.get("wig"): cv.poly([(146, 215), (150, 100), (256, 66), (362, 100), (366, 215), (340, 215), (338, 130), (256, 108), (174, 130), (172, 215)], _c(spec["wig"]), ink)
    if spec.get("turban"):
        t = _c(spec["turban"]); cv.ell((148, 60, 364, 170), t, ink); cv.ell((170, 84, 342, 160), _shade(t, 1.12))
        cv.line([(160, 140), (352, 112)], _shade(t, .8), 5)
        if spec.get("turban_tail"): cv.poly([(330, 130), (372, 200), (350, 300), (322, 220)], _shade(t, .9), ink)
    # face
    ey = 190
    for sx in (-1, 1):
        cx = 256 + sx * 42
        cv.ell((cx-17, ey-9, cx+17, ey+9), (245, 238, 225), ink)
        cv.ell((cx-8+ (-2 if afraid else 0)*sx, ey-8, cx+8+(-2 if afraid else 0)*sx, ey+8), _c(P.get("eye", "#2b1c14")))
        lift = -10 if afraid else 0
        cv.line([(cx-22, ey-24+lift+ (6 if not afraid else 0)*sx*-1*0), (cx+22*1, ey-27+lift+ (3 if sx>0 else 0))], _c(P.get("brow", P.get("hair", "#2a1a12"))), 6)
    cv.line([(256, 195), (248, 232), (262, 236)], _shade(skin, .62), 4)  # nose
    if afraid: cv.ell((238, 255, 274, 280), (110, 50, 45), ink)       # open mouth
    else: cv.line([(232, 258), (256, 264), (282, 256)], (120, 55, 45), 5)
    if spec.get("kohl"): cv.line([(206, 190), (170, 184)], ink, 5); cv.line([(306, 190), (342, 184)], ink, 5)
    if spec.get("marks"): 
        for i in range(3): cv.line([(200+i*8, 215), (206+i*8, 235)], _c(spec["marks"]), 4); cv.line([(300+i*8, 215), (306+i*8, 235)], _c(spec["marks"]), 4)
    # prop in front
    pr = spec.get("prop")
    if pr == "spear": cv.line([(430, 60), (400, 512)], _c("#6b4a2b"), 10); cv.poly([(430, 60), (418, 100), (444, 100)], _c("#9a9189"), ink)
    if pr == "scroll": cv.poly([(330, 400), (440, 380), (452, 470), (342, 490)], _c("#e7d6a8"), ink); cv.line([(350, 420), (430, 410)], _c("#7a6a4a"), 3); cv.line([(352, 440), (432, 430)], _c("#7a6a4a"), 3)
    if pr == "rope": cv.line([(70, 470), (150, 430), (220, 480)], _c("#a8844e"), 10)
    return finish(cv.im, spec.get("light", "#ffd9a0"), seed)

def finish(im, light, seed):
    """Brush texture, soft shading from the upper left, rim light, thin dark edge. Same for everyone."""
    im = im.resize((W, H), Image.LANCZOS)
    a = np.array(im).astype(float); alpha = a[..., 3:4] / 255.0
    rng = np.random.default_rng(seed)
    grain = rng.normal(0, 1, (H, W)); grain = np.array(Image.fromarray(((grain - grain.min()) / (np.ptp(grain)) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.6))).astype(float) / 255
    streak = np.array(Image.fromarray((rng.random((H // 8, W // 2)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(2))).astype(float) / 255
    tex = 0.88 + 0.16 * (0.6 * grain + 0.4 * streak)
    yy, xx = np.mgrid[0:H, 0:W]
    shade = 1.08 - 0.28 * ((xx / W) * 0.7 + (yy / H) * 0.3)           # light from upper left
    mask = Image.fromarray((alpha[..., 0] * 255).astype("uint8"))
    edge = np.array(mask.filter(ImageFilter.GaussianBlur(7))).astype(float) / 255
    rim = np.clip(alpha[..., 0] - edge, 0, 1)[..., None]                # thin light along the inner edge
    lc = np.array(_c(light), float)
    rgb = a[..., :3] * (tex * shade)[..., None] + rim * lc * 0.35 * ((1 - xx / W) * 0.8 + 0.2)[..., None]
    out = np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype("uint8")
    res = Image.fromarray(out, "RGBA")
    return res

PRE = dict(skin="#a8704a", cloth="#7b5233", cloth2="#9a6b43", hair="#241811", ink="#1c120c")
PHA = dict(skin="#b9824f", cloth="#e8dcc0", cloth2="#f4ecd6", hair="#1b1612", ink="#17120d")
FAT = dict(skin="#b07a52", cloth="#1f6b57", cloth2="#d9c27a", hair="#1d1612", ink="#12100c")
SPECS = {
    "oba": dict(pal=PRE, hair_style="long", beard="#2a1b12", prop="spear", marks="#e6d3a5", light="#ffb060"),
    "senenmut": dict(pal=PHA, wig="#161412", kohl=True, collar="#2f6fb5", prop="scroll", light="#ffe0a0"),
    "hasan": dict(pal=FAT, turban="#efe3c2", turban_tail=True, beard="#2c1c12", sash="#c9a24b", prop="rope", light="#ffc88a"),
}

def sheet(path="/downloads/proc_style_sheet.png"):
    ims = []
    for n, sp in SPECS.items():
        ims.append(paint(sp, seed=3)); ims.append(paint(sp, afraid=True, seed=3))
    bgs = [(52, 40, 30), (70, 60, 44), (28, 60, 58)]
    out = Image.new("RGB", (W * 3 // 2, H * 2 // 2 * 1), (0, 0, 0))
    out = Image.new("RGB", (256 * 6, 256), (0, 0, 0))
    for i, im in enumerate(ims):
        bg = Image.new("RGBA", (W, H), bgs[i // 2] + (255,)); bg.alpha_composite(im)
        out.paste(bg.convert("RGB").resize((256, 256), Image.LANCZOS), (256 * i, 0))
    out.save(path)
    for n, sp in SPECS.items(): paint(sp, seed=3).save(f"/tmp/art/proc_{n}.png")

if __name__ == "__main__": sheet()
