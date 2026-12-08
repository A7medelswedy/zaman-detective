"""Who each character is: body, face, skin, hair, costume. Read by make_characters.py.

body: g gender (0 female, 1 male), age (years), mus/wgt/hgt/prop 0..1 (0.5 = average),
race (african, caucasian, asian mix), face {target: weight} ("nose/nose-hump-incr").
Costume rules follow docs/COSTUME_RESEARCH.md. Colours are sRGB hex.
"""

NILE = (0.55, 0.45, 0.0)
SOUTH = (0.8, 0.2, 0.0)
NORTH = (0.3, 0.7, 0.0)
# CC0 beard + moustache strand meshes (MakeHuman community pack bodyparts05, author rehmanpolanski)
VIKING = ("rehmanpolanski_beard_viking", "rehmanpolanski_moustache_viking")
MOUSTACHE = ("rehmanpolanski_moustache_viking",)
# skin a full-length robe always covers (dropped to save triangles)
ROBE_HIDE = ("pelvis", "spine_01", "spine_02", "thigh_", "upperarm_", "calf_", "lowerarm_")


def body(g, age, mus=0.5, wgt=0.5, hgt=0.5, prop=0.5, race=NILE, face=None, stoop=0.0):
    return dict(g=g, age=age, mus=mus, wgt=wgt, hgt=hgt, prop=prop, race=race, face=face or {}, stoop=stoop)


def c(kind, **kw):
    return dict(kind=kind, **kw)


CAST = {
    # ---------------- Pharaonic ----------------
    "senenmut": dict(era="pharaonic",  # scribe: slim, long fine kilt, sash, wig
        body=body(1, 36, mus=0.52, wgt=0.38, hgt=0.52, face={"nose/nose-scale-vert-incr": .7, "head/head-oval": .8, "chin/chin-width-decr": .5}),
        skin=("young_caucasian_male", "#c79a72"), eyes="brown", brows=("eyebrow001", "#17110c"), hair=("short02", "#15100c"), beard=None,
        wear=[c("skirt", fab="linen", col="#f2ead2", top="waist", bottom=0.17, flare=0.05, pleats=26),
              c("belt", fab="linen", col="#2c5fa8", width=0.06),
              c("sash", fab="linen", col="#2c5fa8", width=0.075),
              c("sandals", col="#8a6a3a"), c("hand", item="scroll")]),
    "neferet": dict(era="pharaonic",  # temple noblewoman: sheath dress, usekh, long wig
        body=body(0, 27, mus=0.4, wgt=0.38, hgt=0.5, prop=0.85, face={"nose/nose-volume-decr": .6, "head/head-oval": 1.0, "chin/chin-height-decr": .3}),
        skin=("young_caucasian_female", "#d2a077"), eyes="brown", brows=("eyebrow008", "#14100c"), lashes=True, hair=("toigo_blunt_bob_with_bangs", "#100c0a"), beard=None,
        wear=[c("top", fab="linen", col="#f6eeda", hem="waist", sleeves=0.0, neck=0.10, ease=0.008),
              c("skirt", fab="linen", col="#f6eeda", top="waist", bottom=0.07, flare=-0.01, pleats=34),
              c("belt", fab="linen", col="#2bb3a8", width=0.045),
              c("collar", fab="usekh", col="#ffffff", radius=0.095),
              c("band", col="#d9a93a"),
              c("sandals", col="#c9a05a"), c("armbands", col="#d9a93a")]),
    "bata": dict(era="pharaonic",  # boy: child body, sidelock of youth, short kilt
        body=body(1, 10, mus=0.4, wgt=0.42, hgt=0.5, face={"head/head-round": .6, "cheek/l-cheek-volume-incr": .4}),
        skin=("young_african_male", "#c79066"), eyes="brownlight", brows=("eyebrow003", "#1a140e"), hair=None, beard=None,  # shaved but for the sidelock
        wear=[c("skirt", fab="linen", col="#d9c9a0", top="waist", bottom=0.30, flare=0.03, pleats=10),
              c("belt", fab="leather", col="#8a6a44", width=0.035), c("sidelock", col="#15100a")]),
    "hori": dict(era="pharaonic",  # work-gang foreman: tall heavy muscle, short coarse kilt, headcloth, staff
        body=body(1, 42, mus=0.92, wgt=0.66, hgt=0.72, race=SOUTH, face={"head/head-square": .9, "nose/nose-width1-incr": .6, "chin/chin-width-incr": .6}),
        skin=("middleage_african_male", "#b07a56"), eyes="brown", brows=("eyebrow002", "#120d0a"), hair=None, beard=None,
        wear=[c("skirt", fab="coarse", col="#b39a6a", top="waist", bottom=0.31, flare=0.04, pleats=0),
              c("belt", fab="leather", col="#6a4024", width=0.07),
              c("headcloth", fab="coarse", col="#8a5a34", drop=0.10),
              c("armbands", col="#6a4024"), c("sandals", col="#6a4a2a"), c("hand", item="staff")]),
    "meryt": dict(era="pharaonic",  # baker woman: solid build, ochre work dress, shawl, tied cloth, jar
        body=body(0, 45, mus=0.55, wgt=0.72, hgt=0.38, face={"head/head-round": .8, "nose/nose-width2-incr": .5, "mouth/mouth-scale-horiz-incr": .5}),
        skin=("middleage_african_female", "#e0b089"), eyes="brown", brows=("eyebrow006", "#1c130d"), lashes=True, hair=None, beard=None,
        wear=[c("top", fab="coarse", col="#c06a34", hem="waist", sleeves=0.35, neck=0.075, ease=0.014),
              c("skirt", fab="coarse", col="#c06a34", top="waist", bottom=0.14, flare=0.06, pleats=8),
              c("shawl", fab="coarse", col="#efe3c6", length=0.20),
              c("belt", fab="coarse", col="#efe3c6", width=0.07),
              c("headcloth", fab="coarse", col="#efe3c6", drop=0.14), c("hand", item="jar")]),
    "khenti": dict(era="pharaonic",  # sem-priest: tall, lean, shaved head, long white robe, leopard pelt
        body=body(1, 55, mus=0.35, wgt=0.34, hgt=0.74, face={"head/head-rectangular": .8, "nose/nose-hump-incr": .8, "chin/chin-prominent-incr": .5}),
        skin=("old_caucasian_male", "#b9895f"), eyes="brown", brows=("eyebrow010", "#4a4038"), hair=None, beard=None,
        wear=[c("top", fab="linen", col="#fbf6e8", hem="waist", sleeves=0.0, neck=0.07, ease=0.012),
              c("skirt", fab="linen", col="#fbf6e8", top="waist", bottom=0.07, flare=0.05, pleats=18),
              c("pelt", fab="leopard", col="#ffffff"),
              c("belt", fab="linen", col="#d9a93a", width=0.05), c("sandals", col="#e6d6b0")]),
    "ptahmose": dict(era="pharaonic",  # senior official: portly, long pleated robe, back mantle, usekh, big wig
        body=body(1, 52, mus=0.35, wgt=0.85, hgt=0.45, face={"head/head-round": .9, "chin/chin-width-incr": .5, "cheek/r-cheek-volume-incr": .6, "cheek/l-cheek-volume-incr": .6}),
        skin=("middleage_african_male", "#c89468"), eyes="brown", brows=("eyebrow004", "#14100c"), hair=("toigo_blunt_bob", "#14100c"), beard=None,
        wear=[c("top", fab="linen", col="#f1e3bd", hem="waist", sleeves=0.5, neck=0.06, ease=0.018),
              c("skirt", fab="linen", col="#f1e3bd", top="chestlow", bottom=0.10, flare=0.12, pleats=40),
              c("cape", fab="linen", col="#2c5fa8", length=0.52),
              c("collar", fab="usekh", col="#ffffff", radius=0.12),
              c("sandals", col="#d9b46a"), c("hand", item="flail")]),
    # ---------------- Prehistoric (reasoned reconstruction: hide, fur, beads; no woven cloth) ----------------
    "oba": dict(era="prehistoric",  # lead hunter: biggest body, fur kilt, one-shoulder pelt, spear
        body=body(1, 32, mus=1.0, wgt=0.6, hgt=0.82, race=SOUTH, face={"head/head-square": .7, "chin/chin-prominent-incr": .7, "nose/nose-width1-incr": .5}),
        skin=("young_african_male", "#b98564"), eyes="brown", brows=("eyebrow002", "#1c130d"), hair=("afro01", "#1c130d"), beard=dict(length=0.035, col="#3a281a", mesh=VIKING, decimate=0.7),
        wear=[c("skirt", fab="fur", col="#8a5c38", top="waist", bottom=0.29, flare=0.07, ragged=0.05),
              c("wrap", fab="fur", col="#6a452a", side=1), c("belt", fab="leather", col="#4a2e1a", width=0.06),
              c("beads", col="#e8dcc0", radius=0.10), c("armbands", col="#4a2e1a"), c("hand", item="spear")]),
    "tita": dict(era="prehistoric",  # young gatherer: small, hide wrap dress, pouch, long hair
        body=body(0, 19, mus=0.45, wgt=0.4, hgt=0.3, face={"head/head-triangular": .6, "nose/nose-volume-decr": .5}),
        skin=("young_asian_female", "#d5a27a"), eyes="brownlight", brows=("eyebrow007", "#1c130d"), lashes=True, hair=("long01", "#1c130d"), beard=None,
        wear=[c("top", fab="hide", col="#b08a58", hem="waist", sleeves=0.0, neck=0.05, ease=0.014),
              c("skirt", fab="hide", col="#b08a58", top="waist", bottom=0.27, flare=0.06, ragged=0.07),
              c("belt", fab="leather", col="#5a3a22", width=0.035), c("pouch", col="#7a5030"),
              c("beads", col="#f0e8d4", radius=0.075)]),
    "mimo": dict(era="prehistoric",  # camp child
        body=body(1, 7, wgt=0.5, hgt=0.45, race=SOUTH, face={"head/head-round": 1.0}),
        skin=("young_african_male", "#cc9870"), eyes="brown", brows=("eyebrow003", "#2a1b12"), hair=("short04", "#2a1b12"), beard=None,
        wear=[c("top", fab="hide", col="#9a7a4a", hem="waist", sleeves=0.0, neck=0.05, ease=0.014),
              c("skirt", fab="hide", col="#9a7a4a", top="waist", bottom=0.28, flare=0.05, ragged=0.06),
              c("beads", col="#c9593a", radius=0.065)]),
    "kabo": dict(era="prehistoric",  # elder: stooped, thin, long fur cloak, white hair and long beard
        body=body(1, 78, mus=0.25, wgt=0.36, hgt=0.36, race=SOUTH, stoop=17.0, face={"head/head-age-incr": 1.0, "nose/nose-point-down": .6}),
        skin=("old_african_male", "#c09070"), eyes="brown", brows=("eyebrow011", "#d8d2c6"), hair=("long01", "#d8d2c6"), beard=dict(length=0.17, col="#ded8cc", mesh=VIKING, decimate=0.25),
        wear=[c("top", fab="hide", col="#7a5a38", hem="waist", sleeves=0.4, neck=0.05, ease=0.02),
              c("skirt", fab="hide", col="#7a5a38", top="waist", bottom=0.16, flare=0.07, ragged=0.04),
              c("cape", fab="fur", col="#a08a70", length=0.62, collar=True),
              c("beads", col="#e8dcc0", radius=0.12), c("hand", item="staff")]),
    "sosa": dict(era="prehistoric",  # craftswoman: leather dress, work apron, bead band, bun
        body=body(0, 36, mus=0.6, wgt=0.55, hgt=0.55, face={"head/head-diamond": .7, "nose/nose-scale-depth-incr": .5}),
        skin=("middleage_caucasian_female", "#c8956c"), eyes="brown", brows=("eyebrow009", "#2a1b12"), lashes=True, hair=("ponytail01", "#2a1b12"), beard=None,
        wear=[c("top", fab="leather", col="#8a7a52", hem="waist", sleeves=0.3, neck=0.065, ease=0.012),
              c("skirt", fab="leather", col="#8a7a52", top="waist", bottom=0.20, flare=0.04, ragged=0.025),
              c("apron", fab="hide", col="#c9a674", length=0.42), c("belt", fab="leather", col="#4a2e1a", width=0.045),
              c("band", col="#e8dcc0"), c("beads", col="#7ab0a0", radius=0.09)]),
    "ramo": dict(era="prehistoric",  # second hunter: lean and long-limbed, bead bandolier
        body=body(1, 24, mus=0.7, wgt=0.35, hgt=0.62, prop=0.8, face={"head/head-invertedtriangular": .8, "chin/chin-width-decr": .6}),
        skin=("young_caucasian_male2", "#b98360"), eyes="brownlight", brows=("eyebrow001", "#241811"), hair=("short02", "#241811"), beard=dict(length=0.012, col="#241811"),
        wear=[c("skirt", fab="hide", col="#8a6238", top="waist", bottom=0.33, flare=0.04, ragged=0.08),
              c("sash", fab="leather", col="#4a3220", width=0.05), c("beads", col="#e8dcc0", radius=0.085),
              c("belt", fab="leather", col="#4a2e1a", width=0.045), c("band", col="#a8482a"), c("pouch", col="#5a3a22"), c("hand", item="spear")]),
    "gaba": dict(era="prehistoric",  # matriarch: broad, heavy, woven-fibre shawl, headwrap
        body=body(0, 66, mus=0.45, wgt=0.88, hgt=0.55, race=SOUTH, stoop=6.0, face={"head/head-square": .5, "head/head-fat-incr": .6}),
        skin=("old_african_female", "#a87a5c"), eyes="brown", brows=("eyebrow012", "#7a7268"), lashes=True, hair=None, beard=None,
        wear=[c("top", fab="hide", col="#a8905c", hem="waist", sleeves=0.4, neck=0.065, ease=0.018),
              c("skirt", fab="hide", col="#a8905c", top="waist", bottom=0.12, flare=0.08, ragged=0.03),
              c("shawl", fab="coarse", col="#6a5030", length=0.30), c("headcloth", fab="coarse", col="#8a6a42", drop=0.08),
              c("beads", col="#c9593a", radius=0.13)]),
    # ---------------- Fatimid ----------------
    "ayyub": dict(era="fatimid",  # young scholar: knee tunic with tiraz bands, sirwal, cap, pen box
        body=body(1, 21, mus=0.3, wgt=0.35, hgt=0.46, race=NORTH, face={"head/head-oval": .8, "nose/nose-scale-horiz-decr": .5}),
        skin=("young_caucasian_male", "#d0a178"), eyes="brownlight", brows=("eyebrow005", "#241a12"), hair=None, beard=None,
        wear=[c("legs", fab="linen", col="#e8e0ca", ease=0.022),
              c("top", fab="wool", col="#2a6a5a", hem="waist", sleeves=0.97, neck=0.05, ease=0.014),
              c("skirt", fab="wool", col="#2a6a5a", top="waist", bottom=0.27, flare=0.05),
              c("tiraz", col="#ffffff"), c("belt", fab="leather", col="#4a3020", width=0.05), c("penbox", col="#8a6a3a"),
              c("cap", fab="wool", col="#2c3f6a"), c("shoes", col="#6a4326"), c("hand", item="scroll")]),
    "hasan": dict(era="fatimid",  # sailor/innkeeper: big belly, sleeveless vest, rolled sirwal, headband
        body=body(1, 44, mus=0.75, wgt=0.9, hgt=0.55, face={"head/head-round": .7, "nose/nose-width1-incr": .7, "mouth/mouth-scale-horiz-incr": .6}),
        skin=("middleage_caucasian_male", "#b98660"), eyes="brown", brows=("eyebrow002", "#241811"), hair=None, beard=dict(length=0.045, col="#3d2a1c", mesh=VIKING, decimate=0.7),
        wear=[c("legs", fab="coarse", col="#8a6a44", ease=0.03, length=0.62),
              c("top", fab="stripes", col="#e8dcc0", hem="hip", sleeves=0.12, neck=0.11, ease=0.016),
              c("belt", fab="stripes", col="#a8482a", width=0.12),
              c("headcloth", fab="coarse", col="#a8482a", drop=0.05), c("sandals", col="#5a3a22")]),
    "tariq": dict(era="fatimid",  # spice merchant: long robe + open qaba with tiraz, low turban, pouch
        body=body(1, 47, mus=0.4, wgt=0.6, hgt=0.68, face={"head/head-rectangular": .5, "nose/nose-hump-incr": .7, "nose/nose-point-down": .4}),
        skin=("middleage_caucasian_male", "#dcae86"), eyes="brown", brows=("eyebrow004", "#1b1410"), hair=None, beard=dict(length=0.07, col="#45301f", mesh=VIKING, decimate=0.7),
        wear=[c("garment", name="donitz_monk_robe", hide_bones=ROBE_HIDE, col="#e6d4a4", ease=0.006, decimate=0.35),
              c("garment", name="donitz_monk_robe_hood_off", col="#7a2a4a", ease=0.010, decimate=0.35),
              c("belt", fab="leather", col="#5a3020", width=0.055), c("pouch", col="#7a4a26"),
              c("turban", fab="linen", col="#d9b25a", size=1.0, tail=0.10), c("shoes", col="#8a4a22")]),
    "umm_hamdan": dict(era="fatimid",  # market woman: head-and-shoulder veil, long indigo dress, apron
        body=body(0, 52, mus=0.5, wgt=0.74, hgt=0.36, face={"head/head-round": .5, "nose/nose-volume-incr": .5, "chin/chin-height-incr": .3}),
        skin=("middleage_caucasian_female", "#c89670"), eyes="brown", brows=("eyebrow006", "#241812"), lashes=True, hair=None, beard=None,
        wear=[c("garment", name="donitz_monk_robe", hide_bones=ROBE_HIDE, col="#3a4f8a", ease=0.006, decimate=0.5),
              c("garment", name="donitz_monk_robe_hood", col="#9a3a30", ease=0.008, shift=(0, 0.035, 0.012), decimate=0.5),
              c("belt", fab="coarse", col="#d9c8a0", width=0.06), c("shoes", col="#5a3420")]),
    "qadi_ibrahim": dict(era="fatimid",  # judge: tall old man, wide white robe, dark taylasan, tall imama
        body=body(1, 70, mus=0.3, wgt=0.55, hgt=0.72, stoop=6.0, race=NORTH, face={"head/head-age-incr": .7, "nose/nose-scale-vert-incr": .8, "head/head-rectangular": .5}),
        skin=("old_caucasian_male", "#e0ba92"), eyes="brown", brows=("eyebrow011", "#c8c2b6"), hair=None, beard=dict(length=0.15, col="#cfc9bd", mesh=VIKING, decimate=0.7),
        wear=[c("garment", name="donitz_monk_robe", hide_bones=ROBE_HIDE, col="#f4eedc", ease=0.006, decimate=0.35),
              c("belt", fab="wool", col="#1f2d28", width=0.07),
              c("turban", fab="linen", col="#f6f2e6", size=1.18, tail=0.26, tall=True),
              c("taylasan", fab="linen", col="#e4dcc4"), c("shoes", col="#3a2416")]),
    "nassim": dict(era="fatimid",  # muhtasib: very broad shoulders, rust robe, mantle, dark turban, staff
        body=body(1, 39, mus=0.9, wgt=0.62, hgt=0.66, prop=0.9, race=SOUTH, face={"head/head-square": 1.0, "chin/chin-bones-incr": .8, "nose/nose-flaring-incr": .4}),
        skin=("middleage_african_male", "#b4805a"), eyes="brown", brows=("eyebrow002", "#17100c"), hair=None, beard=dict(length=0.025, col="#17100c"),
        wear=[c("garment", name="donitz_monk_robe", hide_bones=ROBE_HIDE, col="#9a4430", ease=0.006, decimate=0.4),
              c("garment", name="donitz_monk_robe_hood_off", col="#3a2618", ease=0.010, decimate=0.45),
              c("belt", fab="leather", col="#2a1a12", width=0.09), c("pouch", col="#4a2c18"),
              c("turban", fab="wool", col="#33231a", size=0.86, tail=0.16), c("shoes", col="#2c1a10"), c("hand", item="staff")]),
    # ---------------- the player: a 2026 student in a period-neutral travelling cloak ----------------
    "detective": dict(era="all",
        body=body(1, 23, mus=0.5, wgt=0.45, hgt=0.56, face={"head/head-oval": .5, "nose/nose-scale-vert-incr": .3}),
        skin=("young_caucasian_male", "#c4956e"), eyes="brown", brows=("eyebrow001", "#241a12"), hair=("short04", "#241a12"), beard=None,
        wear=[c("legs", fab="coarse", col="#5a4630", ease=0.018),
              c("top", fab="coarse", col="#c8b590", hem="hip", sleeves=0.97, neck=0.05, ease=0.014),
              c("coat", fab="wool", col="#8a6a44", bottom=0.30, sleeves=0.9, open=0.6),
              c("belt", fab="leather", col="#4a2e1a", width=0.05), c("satchel", col="#5a3d22"),
              c("shoes", col="#4a2e1a", height=0.16), c("hand", item="notebook")]),
}
