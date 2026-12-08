"""Claude-authored vector art kit (V8.8). Original work, hand-written SVG.

Run: python tools/assets/svg_kit.py   -> writes game/assets/art/svg/*.svg and
exports PNG to game/assets/art/vector/ (needs resvg-py).
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SVG_DIR = ROOT / "game/assets/art/svg"
PNG_DIR = ROOT / "game/assets/art/vector"

# Palettes subset from tools/assets/palettes.json
GOLD, GOLD_D, GOLD_L = "#e0a83c", "#b07a34", "#ffd966"
SAND, SAND_L, SAND_D = "#d8c096", "#efe2c0", "#b8955a"
INK = "#120f1c"
TURQ, TURQ_D = "#2f7a68", "#1f4a44"
NILE, NILE_L = "#2c7ab5", "#5ec0d8"
RUST, RUST_D = "#c4623a", "#8e2f2a"
PLUM, PLUM_D = "#4a4f8a", "#1a2038"

ART = {}


def svg(name, w, h, body, defs=""):
    ART[name] = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}"><defs>{defs}</defs>{body}</svg>'
    )


def grad(gid, c1, c2, vertical=True):
    x2, y2 = ("0", "1") if vertical else ("1", "0")
    return (f'<linearGradient id="{gid}" x1="0" y1="0" x2="{x2}" y2="{y2}">'
            f'<stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/>'
            f'</linearGradient>')


def shadow(cx, cy, rx):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{rx*0.22:.1f}" fill="#000" opacity=".28"/>'


# ---------------------------------------------------------------- props (128px)
svg("prop_pyramid_stepped", 192, 160, shadow(96, 148, 84) + "".join(
    f'<rect x="{18+i*12}" y="{128-i*17}" width="{156-i*24}" height="17" fill="url(#st)" '
    f'stroke="{SAND_D}" stroke-width="1.2"/>' for i in range(7)
) + f'''
<polygon points="96,10 106,10 174,128 150,128" fill="#000" opacity=".16"/>
<path d="M150 128 L186 142 L186 150 L130 150 Z" fill="{SAND_D}" stroke="{INK}" stroke-width="1"/>
<path d="M150 128 L186 142" stroke="{GOLD_D}" stroke-width="3"/>
<g stroke="{INK}" stroke-width="2" fill="none">
<path d="M28 128V70M40 111V56M170 128V92"/><path d="M28 80h12M40 66h12M170 100h-10M28 100h12"/></g>
<g fill="{RUST}"><rect x="64" y="94" width="26" height="8"/><rect x="102" y="60" width="20" height="8"/></g>
<rect x="85" y="6" width="22" height="12" fill="{GOLD}" stroke="{GOLD_D}"/>''',
    grad("st", SAND_L, SAND))

svg("prop_obelisk", 64, 160, shadow(32, 150, 28) + f'''
<polygon points="20,140 24,24 40,24 44,140" fill="url(#ob)" stroke="{INK}" stroke-width="1.5"/>
<polygon points="24,24 32,4 40,24" fill="{GOLD}" stroke="{GOLD_D}" stroke-width="1.5"/>
<polygon points="32,4 40,24 32,24" fill="{GOLD_L}" opacity=".7"/>
<polygon points="36,24 40,24 44,140 36,140" fill="#000" opacity=".2"/>
<rect x="14" y="140" width="36" height="8" fill="{SAND_D}" stroke="{INK}"/>
<g stroke="{INK}" stroke-width="2" opacity=".7" fill="none"><circle cx="30" cy="48" r="4"/>
<path d="M26 64h8M30 64v14M24 92q6-8 12 0M26 108h8M28 120l4 8"/></g>''',
    grad("ob", "#d9a77a", "#a8683f"))

svg("prop_temple_pylon", 192, 150, shadow(96, 142, 88) + f'''
<polygon points="12,138 28,28 80,28 84,138" fill="url(#py)" stroke="{INK}" stroke-width="1.5"/>
<polygon points="108,138 112,28 164,28 180,138" fill="url(#py)" stroke="{INK}" stroke-width="1.5"/>
<rect x="24" y="22" width="60" height="8" fill="{GOLD_D}"/><rect x="108" y="22" width="60" height="8" fill="{GOLD_D}"/>
<rect x="80" y="40" width="32" height="12" fill="{SAND_D}"/>
<path d="M84 138V70q12-16 24 0V138Z" fill="{INK}"/>
<g fill="{RUST}"><rect x="38" y="30" width="5" height="62"/><rect x="149" y="30" width="5" height="62"/></g>
<g fill="{TURQ}"><path d="M36 30l9 0 -4 -14z"/><path d="M147 30l9 0 -4 -14z"/></g>
<g stroke="{INK}" stroke-width="2" opacity=".5" fill="none"><path d="M30 60h42M30 82h44M30 104h46M120 60h42M120 82h44M120 104h46"/></g>''',
    grad("py", SAND_L, SAND_D))

svg("prop_nile_boat", 192, 112, shadow(96, 100, 80) + f'''
<path d="M10 62 Q96 96 182 62 L170 54 Q96 82 22 54Z" fill="url(#bt)" stroke="{INK}" stroke-width="1.5"/>
<path d="M10 62 Q6 40 18 30 Q14 48 22 54Z" fill="{GOLD}" stroke="{INK}"/>
<path d="M182 62 Q186 40 174 30 Q178 48 170 54Z" fill="{GOLD}" stroke="{INK}"/>
<rect x="86" y="14" width="3" height="46" fill="{SAND_D}"/>
<path d="M89 16 Q130 28 89 54Z" fill="{SAND_L}" stroke="{SAND_D}"/>
<rect x="60" y="40" width="28" height="14" fill="{RUST_D}" stroke="{INK}"/>
<path d="M0 90 q16-8 32 0 t32 0 t32 0 t32 0 t32 0 t32 0" fill="none" stroke="{NILE_L}" stroke-width="3"/>''',
    grad("bt", "#a8683f", "#5a3b3a"))

svg("prop_oil_lamp", 96, 80, shadow(48, 72, 36) + f'''
<path d="M14 40 Q20 62 48 62 Q72 62 74 44 L86 36 L74 30 Q60 40 14 40Z" fill="url(#lp)" stroke="{INK}" stroke-width="1.5"/>
<ellipse cx="38" cy="38" rx="22" ry="5" fill="{GOLD_D}" stroke="{INK}"/>
<path d="M10 40 Q4 36 8 30" stroke="{GOLD_D}" stroke-width="4" fill="none" stroke-linecap="round"/>
<path d="M8 28 Q2 14 8 6 Q16 16 8 28Z" fill="#f08a24"/><path d="M8 26 Q5 16 8 11 Q12 18 8 26Z" fill="#fff1a8"/>
<circle cx="8" cy="22" r="14" fill="#ffc247" opacity=".18"/>''',
    grad("lp", GOLD, "#7a4a2a"))

svg("prop_papyrus_scroll", 96, 96, shadow(48, 86, 38) + f'''
<rect x="16" y="22" width="64" height="52" fill="url(#pp)" stroke="{SAND_D}" stroke-width="1.5"/>
<rect x="10" y="16" width="14" height="64" rx="7" fill="{SAND_L}" stroke="{SAND_D}" stroke-width="1.5"/>
<rect x="72" y="16" width="14" height="64" rx="7" fill="{SAND}" stroke="{SAND_D}" stroke-width="1.5"/>
<g stroke="{RUST_D}" stroke-width="2.4" stroke-linecap="round" fill="none" opacity=".85">
<path d="M28 34h40M28 44h30M28 54h38M28 64h22"/></g>
<circle cx="64" cy="64" r="6" fill="{RUST}" stroke="{RUST_D}"/>''',
    grad("pp", SAND_L, SAND))

svg("prop_scarab", 96, 96, shadow(48, 86, 34) + f'''
<ellipse cx="48" cy="52" rx="26" ry="30" fill="url(#sc)" stroke="{INK}" stroke-width="2"/>
<path d="M48 22V82M30 40Q48 48 66 40" stroke="{INK}" stroke-width="1.8" fill="none" opacity=".7"/>
<circle cx="48" cy="22" r="10" fill="{TURQ_D}" stroke="{INK}" stroke-width="2"/>
<path d="M24 34Q8 28 6 44Q14 50 26 48Z M72 34Q88 28 90 44Q82 50 70 48Z" fill="{GOLD}" stroke="{GOLD_D}" stroke-width="1.5"/>
<ellipse cx="40" cy="38" rx="6" ry="9" fill="#fff" opacity=".22"/>
<circle cx="48" cy="86" r="0"/>''',
    grad("sc", "#3f9467", "#1f4a44"))

svg("prop_scales", 112, 112, shadow(56, 104, 32) + f'''
<rect x="52" y="22" width="8" height="78" fill="{GOLD_D}" stroke="{INK}"/>
<rect x="30" y="98" width="52" height="8" rx="3" fill="{GOLD}" stroke="{INK}"/>
<rect x="14" y="20" width="84" height="6" rx="3" fill="{GOLD}" stroke="{INK}"/>
<circle cx="56" cy="16" r="8" fill="{GOLD_L}" stroke="{GOLD_D}" stroke-width="2"/>
<g stroke="{GOLD_D}" stroke-width="1.5"><path d="M18 26L8 66M18 26L30 66M94 26L82 66M94 26L106 66"/></g>
<path d="M6 66h26q-2 14-13 14T6 66Z" fill="url(#sl)" stroke="{INK}"/>
<path d="M80 66h26q-2 14-13 14T80 66Z" fill="url(#sl)" stroke="{INK}"/>''',
    grad("sl", GOLD_L, GOLD_D))

svg("prop_fatimid_lantern", 80, 128, shadow(40, 120, 26) + f'''
<path d="M40 2v14" stroke="{GOLD_D}" stroke-width="3"/>
<path d="M22 22 L40 12 L58 22Z" fill="{GOLD}" stroke="{INK}" stroke-width="1.5"/>
<path d="M20 22H60L66 62Q66 78 52 92H28Q14 78 14 62Z" fill="url(#ln)" stroke="{INK}" stroke-width="1.5"/>
<g fill="{PLUM_D}" opacity=".85"><path d="M30 34q10-10 20 0V54H30Z"/><path d="M26 62h28v14H26Z"/></g>
<g fill="#ffe08a"><circle cx="40" cy="44" r="5"/><circle cx="32" cy="69" r="3"/><circle cx="40" cy="69" r="3"/><circle cx="48" cy="69" r="3"/></g>
<path d="M28 92h24l-4 10H32Z" fill="{GOLD}" stroke="{INK}"/><circle cx="40" cy="108" r="5" fill="{GOLD_D}"/>
<circle cx="40" cy="50" r="40" fill="#ffe08a" opacity=".1"/>''',
    grad("ln", "#b0453f", "#4a1f2e"))

svg("prop_mashrabiya", 128, 128, f'''
<rect x="6" y="6" width="116" height="116" rx="6" fill="url(#mw)" stroke="{INK}" stroke-width="2"/>
<path d="M18 118V52Q18 20 64 14Q110 20 110 52V118Z" fill="{PLUM_D}" stroke="{GOLD_D}" stroke-width="3"/>
''' + "".join(
    f'<circle cx="{x}" cy="{y}" r="5" fill="none" stroke="{GOLD}" stroke-width="2"/>'
    f'<path d="M{x-8} {y}h16M{x} {y-8}v16" stroke="{GOLD_D}" stroke-width="1.4"/>'
    for y in range(34, 116, 16) for x in range(30, 106, 16)
) + f'<rect x="10" y="108" width="108" height="10" fill="{GOLD_D}"/>',
    grad("mw", "#7a4a2a", "#3a2d3d"))

svg("prop_astrolabe", 112, 128, shadow(56, 120, 34) + f'''
<circle cx="56" cy="16" r="8" fill="none" stroke="{GOLD_D}" stroke-width="4"/>
<circle cx="56" cy="64" r="44" fill="url(#as)" stroke="{INK}" stroke-width="2"/>
<circle cx="56" cy="64" r="36" fill="none" stroke="{INK}" stroke-width="1.2" opacity=".6"/>
<circle cx="56" cy="64" r="22" fill="none" stroke="{INK}" stroke-width="1.2" opacity=".6"/>
<path d="M56 24V104M16 64H96" stroke="{INK}" stroke-width="1.4" opacity=".6"/>
<path d="M56 30 L64 64 L56 98 L48 64Z" fill="{TURQ}" opacity=".85" stroke="{INK}"/>
<path d="M14 80L98 46" stroke="{GOLD_L}" stroke-width="5" stroke-linecap="round"/><circle cx="56" cy="64" r="4" fill="{RUST}"/>
<g stroke="{INK}" stroke-width="1.2">''' + "".join(
    f'<path d="M{56+44*__import__("math").cos(a*0.2618):.1f} {64+44*__import__("math").sin(a*0.2618):.1f}'
    f'L{56+39*__import__("math").cos(a*0.2618):.1f} {64+39*__import__("math").sin(a*0.2618):.1f}"/>' for a in range(24)
) + '</g>', grad("as", GOLD_L, GOLD_D))

svg("prop_cave_painting", 160, 112, f'''
<rect x="4" y="4" width="152" height="104" rx="10" fill="url(#cv)" stroke="{INK}" stroke-width="3"/>
<g fill="none" stroke="#c26a2b" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round">
<path d="M30 70q10-18 28-14q8 2 14 10l-4 14M44 56l-6-12 8-2M62 64l10 4"/>
<path d="M92 84q10-26 30-20M108 72l-4-12M122 64l8 14"/></g>
<g fill="none" stroke="#e8dcc0" stroke-width="3" stroke-linecap="round">
<circle cx="120" cy="30" r="8"/><path d="M24 34l6 14M34 30l6 14M44 34l6 14"/></g>
<g fill="#e8dcc0" opacity=".9"><circle cx="76" cy="26" r="2"/><circle cx="86" cy="32" r="2"/><circle cx="96" cy="24" r="2"/></g>
<path d="M4 90Q40 80 80 94T156 88V108H4Z" fill="#000" opacity=".25"/>''',
    '<radialGradient id="cv" cx=".5" cy=".4" r=".8"><stop offset="0" stop-color="#6b5a4a"/><stop offset="1" stop-color="#2b2330"/></radialGradient>')

svg("prop_fire_pit", 112, 96, shadow(56, 84, 44) + f'''
<ellipse cx="56" cy="72" rx="42" ry="14" fill="#3a2d3d" stroke="{INK}" stroke-width="1.5"/>
<g fill="#9c8468" stroke="{INK}"><ellipse cx="22" cy="68" rx="9" ry="6"/><ellipse cx="38" cy="80" rx="9" ry="6"/>
<ellipse cx="62" cy="82" rx="9" ry="6"/><ellipse cx="84" cy="74" rx="9" ry="6"/><ellipse cx="90" cy="62" rx="8" ry="5"/></g>
<path d="M30 70L82 56M34 56L80 72" stroke="#5a3b3a" stroke-width="7" stroke-linecap="round"/>
<path d="M56 62Q36 44 50 24Q52 38 62 30Q60 14 68 6Q86 30 74 48Q80 56 56 62Z" fill="#f08a24"/>
<path d="M56 60Q46 48 54 36Q58 44 64 40Q70 52 56 60Z" fill="#ffc247"/>
<path d="M56 58Q52 52 56 46Q60 52 56 58Z" fill="#fff1a8"/>
<circle cx="56" cy="46" r="46" fill="#f08a24" opacity=".12"/>''',
    "")

# ---------------------------------------------------------------- costumes (96x128 overlays)
def figure_base(skin="#a8683f"):
    return f'<circle cx="48" cy="30" r="14" fill="{skin}" stroke="{INK}" stroke-width="1.5"/>' \
           f'<path d="M28 124V70Q28 52 48 52T68 70V124Z" fill="#e8dcc0" stroke="{INK}" stroke-width="1.5"/>'


svg("costume_priest", 96, 128, figure_base() + f'''
<path d="M30 70L66 58V74L30 86Z" fill="#c26a2b" stroke="{INK}"/>
<g fill="{INK}" opacity=".7"><circle cx="38" cy="76" r="2"/><circle cx="48" cy="72" r="2"/><circle cx="58" cy="68" r="2"/><circle cx="44" cy="84" r="2"/></g>
<path d="M30 22Q48 -4 66 22L62 30Q48 14 34 30Z" fill="url(#hd)" stroke="{INK}" stroke-width="1.5"/>
<path d="M34 14Q48 -10 62 14" fill="none" stroke="{GOLD_L}" stroke-width="3"/>
<rect x="28" y="52" width="40" height="7" rx="3" fill="{GOLD}" stroke="{GOLD_D}"/>
<circle cx="43" cy="30" r="1.6" fill="{INK}"/><circle cx="54" cy="30" r="1.6" fill="{INK}"/>''',
    grad("hd", TURQ, TURQ_D))

svg("costume_overseer", 96, 128, figure_base("#8a5a3a") + f'''
<path d="M28 64H68V76H28Z" fill="{RUST_D}" stroke="{INK}"/>
<path d="M32 18Q48 8 64 18L66 26H30Z" fill="#efe2c0" stroke="{INK}" stroke-width="1.5"/>
<path d="M62 56L90 94" stroke="#7a4a2a" stroke-width="5" stroke-linecap="round"/><circle cx="90" cy="96" r="4" fill="{GOLD}"/>
<path d="M30 92H66" stroke="{INK}" stroke-width="3"/>
<circle cx="43" cy="31" r="1.6" fill="{INK}"/><circle cx="54" cy="31" r="1.6" fill="{INK}"/>''')

svg("costume_scribe", 96, 128, figure_base("#b07a50") + f'''
<path d="M32 18Q48 4 64 18L64 32Q56 20 48 20T32 32Z" fill="{INK}" stroke="{INK}"/>
<path d="M28 66Q48 74 68 66V74Q48 82 28 74Z" fill="{GOLD}" stroke="{GOLD_D}"/>
<rect x="56" y="82" width="32" height="10" rx="3" fill="{SAND_L}" stroke="{SAND_D}" transform="rotate(-12 56 82)"/>
<path d="M62 74L78 62" stroke="{RUST_D}" stroke-width="3" stroke-linecap="round"/>
<circle cx="43" cy="31" r="1.6" fill="{INK}"/><circle cx="54" cy="31" r="1.6" fill="{INK}"/>''')

svg("costume_qadi", 96, 128, f'''
<circle cx="48" cy="34" r="13" fill="#b07a50" stroke="{INK}" stroke-width="1.5"/>
<path d="M26 126V74Q26 54 48 54T70 74V126Z" fill="url(#qd)" stroke="{INK}" stroke-width="1.5"/>
<path d="M28 60Q48 80 68 60" fill="none" stroke="{GOLD}" stroke-width="3"/>
<ellipse cx="48" cy="16" rx="22" ry="14" fill="#faf4e4" stroke="{INK}" stroke-width="1.5"/>
<path d="M28 20Q48 28 68 20" fill="none" stroke="{SAND_D}" stroke-width="2"/>
<path d="M42 22Q48 8 56 22" fill="none" stroke="{SAND_D}"/>
<path d="M40 44Q48 56 56 44Q48 50 40 44Z" fill="{INK}" opacity=".8"/>
<circle cx="43" cy="33" r="1.6" fill="{INK}"/><circle cx="54" cy="33" r="1.6" fill="{INK}"/>''',
    grad("qd", "#1f4a44", "#0b0e1a"))

svg("costume_merchant", 96, 128, figure_base("#a8683f") + f'''
<path d="M28 124V78Q48 66 68 78V124Z" fill="url(#mc)" stroke="{INK}" stroke-width="1.5"/>
<path d="M30 20Q48 4 66 20L62 28H34Z" fill="{RUST}" stroke="{INK}" stroke-width="1.5"/>
<path d="M30 70H66" stroke="{GOLD}" stroke-width="5"/><circle cx="48" cy="70" r="4" fill="{GOLD_L}" stroke="{GOLD_D}"/>
<path d="M66 82q12 10 6 28L58 104Z" fill="{SAND_D}" stroke="{INK}"/>
<circle cx="43" cy="31" r="1.6" fill="{INK}"/><circle cx="54" cy="31" r="1.6" fill="{INK}"/>''',
    grad("mc", "#e07a4a", "#7a2c3c"))

# ---------------------------------------------------------------- UI ornaments per era
ERA_UI = {
    "prehistoric": ("#2b2330", "#c26a2b", "#f08a24", "#e8dcc0"),
    "pharaonic": ("#1c1830", GOLD, GOLD_L, "#efe2c0"),
    "fatimid": ("#141a32", "#b8955a", "#ffe08a", "#faf4e4"),
}
for era, (bg, edge, hi, txt) in ERA_UI.items():
    def corner(extra=""):
        return extra
    # panel border (9-slice friendly 96x96)
    deco = {
        "prehistoric": f'<path d="M10 22q6-12 12 0M74 74q6 12 12 0" stroke="{hi}" stroke-width="2" fill="none"/>',
        "pharaonic": f'<path d="M8 8h18v4H12v14H8zM88 88H70v-4h14V70h4z" fill="{hi}"/><rect x="12" y="12" width="3" height="3" fill="{INK}"/>',
        "fatimid": f'<path d="M8 20Q8 8 20 8" fill="none" stroke="{hi}" stroke-width="3"/><circle cx="20" cy="20" r="3" fill="{hi}"/><path d="M88 76Q88 88 76 88" fill="none" stroke="{hi}" stroke-width="3"/>',
    }[era]
    svg(f"ui_panel_{era}", 96, 96, f'''
<rect x="2" y="2" width="92" height="92" rx="8" fill="{bg}" opacity=".94" stroke="{edge}" stroke-width="3"/>
<rect x="7" y="7" width="82" height="82" rx="5" fill="none" stroke="{hi}" stroke-width="1" opacity=".7"/>{deco}''')
    svg(f"ui_divider_{era}", 192, 16, f'''
<path d="M4 8H78M114 8H188" stroke="{edge}" stroke-width="2"/>
<path d="M96 1L105 8 96 15 87 8Z" fill="{hi}" stroke="{edge}"/><circle cx="80" cy="8" r="2.5" fill="{edge}"/><circle cx="112" cy="8" r="2.5" fill="{edge}"/>''')
    for state, (f1, f2, off) in {"normal": (edge, bg, 0), "hover": (hi, edge, 0), "pressed": (edge, bg, 3)}.items():
        svg(f"ui_button_{era}_{state}", 160, 44, f'''
<rect x="3" y="{5+off}" width="154" height="36" rx="10" fill="#000" opacity=".3"/>
<rect x="3" y="{3+off}" width="154" height="36" rx="10" fill="url(#b{state})" stroke="{INK if state!='hover' else '#fff'}" stroke-width="2"/>
<rect x="8" y="{7+off}" width="144" height="10" rx="5" fill="#fff" opacity=".14"/>''',
            grad(f"b{state}", f1, f2))

svg("ui_title_banner", 480, 120, f'''
<path d="M10 30H60L80 10H400L420 30H470L450 60 470 90H420L400 110H80L60 90H10L30 60Z" fill="url(#tb)" stroke="{GOLD_L}" stroke-width="3"/>
<path d="M88 18H392L408 34H72Z" fill="#fff" opacity=".1"/>
<path d="M80 100H400" stroke="{GOLD}" stroke-width="2" opacity=".6"/>
<circle cx="240" cy="14" r="7" fill="{GOLD_L}" stroke="{GOLD_D}" stroke-width="2"/>''',
    grad("tb", PLUM, "#0b0e1a"))

svg("ui_objection_banner", 360, 120, f'''
<polygon points="6,34 70,6 130,28 190,2 250,26 310,4 354,32 340,62 354,92 300,114 240,92 180,116 120,94 60,112 12,86 22,60" fill="url(#ob2)" stroke="#fff" stroke-width="4" stroke-linejoin="round"/>
<polygon points="22,40 76,18 130,38 190,14 250,36 310,16 338,38 328,60 338,84 300,100 240,80 180,102 120,82 60,98 28,80 36,60" fill="none" stroke="{GOLD_L}" stroke-width="2"/>''',
    grad("ob2", "#e0341f", "#7a1010"))

# ---------------------------------------------------------------- icons (64px)
def icon(name, glyph, c1, c2):
    svg(name, 64, 64, f'''<circle cx="32" cy="32" r="29" fill="url(#ic)" stroke="{INK}" stroke-width="2.5"/>
<circle cx="32" cy="32" r="24" fill="none" stroke="#fff" stroke-width="1" opacity=".35"/>{glyph}''', grad("ic", c1, c2))


W = "#faf4e4"
icon("icon_coin", f'<circle cx="32" cy="32" r="14" fill="none" stroke="{INK}" stroke-width="3"/><path d="M26 32h12M32 24v16" stroke="{INK}" stroke-width="3"/>', GOLD_L, GOLD_D)
icon("icon_hint_lamp", f'<path d="M20 38Q24 48 34 48Q44 48 44 40L50 36 44 32Q36 38 20 38Z" fill="{W}"/><path d="M18 30Q16 22 20 18Q26 24 18 30Z" fill="#ffc247"/>', "#7a4a2a", "#2a1f2e")
icon("icon_sun", "".join(f'<path d="M32 10v8" stroke="{W}" stroke-width="3" transform="rotate({a} 32 32)"/>' for a in range(0, 360, 45)) + f'<circle cx="32" cy="32" r="10" fill="{W}"/>', "#f08a24", "#c26a2b")
icon("icon_moon", f'<path d="M40 14A18 18 0 1 0 50 40A14 14 0 0 1 40 14Z" fill="{W}"/>', PLUM, PLUM_D)
icon("icon_quest_scroll", f'<rect x="18" y="16" width="28" height="32" rx="3" fill="{W}"/><path d="M23 24h18M23 30h18M23 36h12" stroke="{RUST_D}" stroke-width="2.5"/>', RUST, RUST_D)
icon("icon_pin", f'<circle cx="32" cy="24" r="9" fill="{W}"/><path d="M32 33L32 52" stroke="{W}" stroke-width="3"/>', "#e0341f", "#7a1010")
icon("icon_clue_object", f'<path d="M32 14L46 22V38L32 48 18 38V22Z" fill="{W}" stroke="{INK}" stroke-width="2"/><path d="M32 14V48M18 22L46 38" stroke="{INK}" opacity=".5"/>', TURQ, TURQ_D)
icon("icon_clue_statement", f'<path d="M16 18H48V38H34L26 48V38H16Z" fill="{W}"/><path d="M22 25h20M22 31h14" stroke="{INK}" stroke-width="2.5"/>', NILE, "#1c4a6e")
icon("icon_clue_footprint", f'<ellipse cx="28" cy="34" rx="7" ry="11" fill="{W}"/><ellipse cx="42" cy="28" rx="6" ry="10" fill="{W}"/>', "#8a4b2e", "#3a2d3d")
icon("icon_clue_document", f'<path d="M20 14H38L46 22V50H20Z" fill="{W}"/><path d="M38 14V22H46" fill="{SAND}"/><path d="M25 30h16M25 36h16M25 42h10" stroke="{INK}" stroke-width="2"/>', SAND_D, "#5a3b3a")
icon("icon_clue_testimony", f'<circle cx="32" cy="24" r="9" fill="{W}"/><path d="M16 50Q16 36 32 36T48 50Z" fill="{W}"/>', PLUM, PLUM_D)
icon("icon_item_key", f'<circle cx="24" cy="26" r="9" fill="none" stroke="{W}" stroke-width="4"/><path d="M31 32L48 48M42 42l5-5M46 46l5-5" stroke="{W}" stroke-width="4" stroke-linecap="round"/>', GOLD_D, "#4b2e2a")
icon("icon_item_amulet", f'<path d="M32 14Q46 20 46 34Q46 46 32 52Q18 46 18 34Q18 20 32 14Z" fill="{W}"/><circle cx="32" cy="32" r="6" fill="{TURQ}"/>', TURQ, TURQ_D)
icon("icon_fragment", f'<path d="M32 12L48 26 42 48H22L16 26Z" fill="{W}" opacity=".95"/><path d="M32 12V48M16 26L42 48" stroke="{NILE_L}" stroke-width="2"/>', "#7a74b8", "#2c3560")
icon("icon_notebook", f'<rect x="19" y="14" width="26" height="36" rx="3" fill="{W}"/><path d="M19 22h-3M19 32h-3M19 42h-3" stroke="{W}" stroke-width="3"/><path d="M26 24h14M26 30h14" stroke="{INK}" stroke-width="2.5"/>', "#4a6a78", "#2f4858")
icon("icon_lie", f'<path d="M32 14L50 48H14Z" fill="{W}"/><path d="M32 26V38" stroke="{RUST_D}" stroke-width="4"/><circle cx="32" cy="43" r="2.4" fill="{RUST_D}"/>', "#e0341f", "#7a1010")
icon("icon_truth", f'<path d="M18 33L28 43 47 22" fill="none" stroke="{W}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>', "#3f9467", "#1f5e4a")
icon("icon_echo", f'<circle cx="32" cy="32" r="6" fill="{W}"/><circle cx="32" cy="32" r="13" fill="none" stroke="{W}" stroke-width="3"/><circle cx="32" cy="32" r="20" fill="none" stroke="{W}" stroke-width="2" opacity=".6"/>', "#5ec0d8", "#1c4a6e")
icon("icon_time", f'<circle cx="32" cy="32" r="17" fill="none" stroke="{W}" stroke-width="3.5"/><path d="M32 20V33L41 38" stroke="{W}" stroke-width="3.5" stroke-linecap="round" fill="none"/>', "#b8a8e0", "#4a4f8a")
icon("icon_accuse", f'<path d="M20 48L40 28M34 18L46 30L40 36L28 24ZM16 48h16" stroke="{W}" stroke-width="4" stroke-linecap="round" fill="{W}"/>', RUST, RUST_D)

exec(compile((pathlib.Path(__file__).parent / "svg_items.py").read_text(encoding="utf-8"), "svg_items.py", "exec"))


def main():
    SVG_DIR.mkdir(parents=True, exist_ok=True)
    PNG_DIR.mkdir(parents=True, exist_ok=True)
    try:
        import resvg_py
    except ImportError:
        resvg_py = None
        print("resvg-py missing: SVG only")
    for name, text in ART.items():
        (SVG_DIR / f"{name}.svg").write_text(text, encoding="utf-8")
        if resvg_py:
            data = resvg_py.svg_to_bytes(svg_string=text, zoom=2)
            (PNG_DIR / f"{name}.png").write_bytes(bytes(data))
    print(len(ART), "assets")


if __name__ == "__main__":
    sys.exit(main())
