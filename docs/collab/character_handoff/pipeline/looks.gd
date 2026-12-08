class_name Looks3D
extends RefCounted
## How each person is dressed in 3D. Keys: skin, cloth (main), cloth2 (trim), hair,
## headgear (wig/nemes/turban/turban2/imama/kufi/khimar/headband/hair/long_hair/scarf/none),
## beard, beard_long, prop, height, female, build, head, shoulders, legs, belly, stoop.
## Garment TYPES (silhouette, not recolour): kilt (+kilt_ymin length), tunic (+tunic_ymax,
## sleeves 0/1), trousers, robe (+robe_flare/robe_len/robe_panel), coat (open kaftan layer),
## cape, mantle, apron, pouch, penbox, bandolier, shoulder_pad, sash, usekh, leopard, pelt,
## shawl, collar, satchel, sidelock. Face marks: kohl, wrinkles, scar, earrings.
## Every character is a distinct person: body, garment type, headgear, tone all vary.
## Colours follow the era palettes in docs/ART_DIRECTION_V2.md; costume choices follow cited period sources.

const LOOKS := {
	# ---- Pharaonic (New Kingdom, village of the tomb builders) ----
	# scribe: LONG fine kilt to the shin + diagonal sash (scribal dress in tomb paintings), slim
	"senenmut": {"skin": "#caa07a", "kohl": true, "shoulders": 0.94, "cloth": "#f0e6cc", "cloth2": "#2c5fa8", "kilt": true, "kilt_ymin": 0.34, "sash": true, "headgear": "wig", "hair": "#16120e", "prop": "scroll", "height": 0.97, "build": 0.92, "head": 1.02},
	# noblewoman: sheath dress + usekh broad collar (tomb-painting formal wear); art convention: paler skin
	"neferet": {"female": true, "skin": "#eec9a2", "kohl": true, "earrings": true, "cloth": "#f4ead2", "cloth2": "#2bb3a8", "robe": true, "tunic": true, "usekh": true, "headgear": "wig", "hair": "#14100c", "height": 0.93, "build": 0.90, "head": 0.96},
	# boy: short kilt + sidelock of youth (Egyptian children wore the head shaved but for one braid)
	"bata": {"skin": "#bd8a5e", "cloth": "#d9c9a0", "cloth2": "#9a7a4a", "kilt": true, "sidelock": true, "headgear": "hair", "hair": "#1a140e", "height": 0.78, "build": 0.85, "head": 1.08},
	# work-gang foreman: SHORT coarse kilt, bare chest, cloth headband, broad and sun-dark from the site
	"hori": {"skin": "#8a5632", "shoulders": 1.12, "cloth": "#a08a5e", "cloth2": "#7a4a2a", "kilt": true, "kilt_ymin": 0.58, "headgear": "scarf", "prop": "staff", "height": 1.06, "build": 1.12, "head": 1.0},
	# baker/market woman: working dress + shoulder shawl, carrying an amphora
	"meryt": {"female": true, "skin": "#d9ad7e", "earrings": true, "belly": 1.04, "cloth": "#c9703a", "cloth2": "#f0e6cc", "robe": true, "tunic": true, "shawl": true, "headgear": "scarf", "prop": "jar", "height": 0.92, "build": 1.05, "head": 1.0},
	# sem-priest: white robe, shaved head, leopard pelt (sourced sem regalia)
	"khenti": {"skin": "#b0805a", "shoulders": 1.04, "cloth": "#f6f0e0", "cloth2": "#e0b040", "trousers": true, "robe": true, "tunic": true, "headgear": "none", "leopard": true, "height": 1.02, "build": 1.0, "head": 0.98},
	# senior official: long pleated robe + noble's back cape + usekh collar, full wig (officials' statues)
	"ptahmose": {"skin": "#a06a3c", "kohl": true, "belly": 1.08, "cloth": "#f1e3bd", "cloth2": "#2c5fa8", "trousers": true, "robe": true, "robe_len": 1.0, "robe_flare": 0.42, "tunic": true, "usekh": true, "headgear": "wig", "hair": "#14100c", "height": 1.0, "build": 1.06, "head": 1.0},
	# ---- Prehistoric (Neolithic camp, ~7000 BC: hides, furs, bone beads) ----
	# lead hunter: fur kilt + diagonal pelt sash, spear; the biggest build in the camp
	"oba": {"skin": "#9c6a42", "scar": true, "shoulders": 1.07, "cloth": "#7b5233", "cloth2": "#5a3a22", "kilt": true, "pelt": true, "headgear": "long_hair", "hair": "#241811", "beard": true, "prop": "spear", "height": 1.05, "build": 1.14, "head": 0.98},
	# gatherer: hide wrap + gatherer's pouch at the belt
	"tita": {"female": true, "skin": "#e6c096", "cloth": "#8a6a3a", "cloth2": "#e8dcc0", "kilt": true, "tunic": true, "pouch": true, "headgear": "long_hair", "hair": "#1c130d", "height": 0.9, "build": 0.92, "head": 1.0},
	# camp kid: small hide wrap
	"mimo": {"skin": "#b98a5e", "cloth": "#8a6a3a", "cloth2": "#5a3a22", "kilt": true, "headgear": "hair", "hair": "#2a1b12", "height": 0.7, "build": 0.85, "head": 1.10},
	# elder: heavy fur robe + thick fur collar, grey hair and beard, stooped-short
	"kabo": {"skin": "#8a5c3c", "wrinkles": true, "stoop": 9.0, "cloth": "#6b4a2b", "cloth2": "#3a2a1c", "robe": true, "tunic": true, "mantle": true, "headgear": "long_hair", "hair": "#cfc8bc", "beard": true, "height": 0.95, "build": 0.95, "head": 1.04},
	# craftswoman: leather robe + work apron + bead band
	"sosa": {"female": true, "skin": "#d8b48a", "earrings": true, "cloth": "#7a8a5a", "cloth2": "#8a6a44", "robe": true, "tunic": true, "apron": true, "headgear": "long_hair", "hair": "#2a1b12", "height": 0.92, "build": 1.0, "head": 0.96},
	# second hunter: leaner than oba, bone-bead bandolier + one-shoulder fur pad (no pelt sash)
	"ramo": {"skin": "#a5714a", "scar": true, "cloth": "#7b5233", "cloth2": "#3a2a1c", "kilt": true, "bandolier": true, "shoulder_pad": true, "headgear": "hair", "hair": "#241811", "beard": true, "height": 1.0, "build": 1.0, "head": 1.0},
	# matriarch: heavy build, darkest skin in the cast, woven shawl
	"gaba": {"female": true, "skin": "#7c4e30", "wrinkles": true, "belly": 1.10, "cloth": "#b8a070", "cloth2": "#6a5030", "robe": true, "tunic": true, "shawl": true, "headgear": "scarf", "height": 1.0, "build": 1.16, "head": 1.02},
	# ---- Fatimid (11th-century Cairo: each role gets its OWN garment type) ----
	# young scholar/forger: SHORT tunic to the knee + sirwal trousers + kufi cap + scribe's pen-box
	# (dawat) at the belt; clean shaven, bare calves (scribal/student dress)
	"ayyub": {"skin": "#eccaa4", "shoulders": 0.92, "cloth": "#2a6a5a", "cloth2": "#d9c27a", "tunic": true, "tunic_ymin": 0.45, "sleeves": 1.0, "trousers": true, "headgear": "kufi", "penbox": true, "prop": "scroll", "height": 0.98, "build": 0.94, "head": 1.02},
	# sailor/innkeeper: SLEEVELESS short vest over bare arms + sirwal + headband, the broad man of the street
	"hasan": {"skin": "#b0805a", "belly": 1.16, "shoulders": 1.06, "cloth": "#e8e0c8", "cloth2": "#7a5a2a", "tunic": true, "sleeves": 0.0, "trousers": true, "headgear": "hair", "hair": "#241811", "beard": true, "height": 1.0, "build": 1.14, "head": 1.0},
	# spice merchant: layered kaftan — robe + open over-coat (qaba) + belt pouch + low wrap turban
	"tariq": {"skin": "#dcb288", "cloth": "#6a2a4a", "cloth2": "#d9c27a", "trousers": true, "robe": true, "robe_panel": true, "tunic": true, "coat": true, "pouch": true, "headgear": "turban2", "beard": true, "height": 1.02, "build": 1.0, "head": 0.96},
	# market woman: khimar veiling head AND shoulders + long dress + work apron, solid build
	"umm_hamdan": {"female": true, "skin": "#b5885e", "belly": 1.08, "cloth": "#2b3a6a", "cloth2": "#d9c27a", "trousers": true, "robe": true, "robe_len": 0.92, "tunic": true, "apron": true, "headgear": "khimar", "height": 0.92, "build": 1.08, "head": 1.0},
	# judge: wide-flare jubba with dark front panel + tall imama with back tail + long grey beard
	# (formal judicial dress; Maqrizi on qadis' black/formal robes)
	"qadi_ibrahim": {"skin": "#e2bd90", "wrinkles": true, "stoop": 5.0, "cloth": "#f2ecda", "cloth2": "#1a2a24", "trousers": true, "robe": true, "robe_len": 0.90, "robe_flare": 0.46, "robe_panel": true, "tunic": true, "headgear": "imama", "hair": "#b8b0a4", "beard": true, "beard_long": true, "height": 1.03, "build": 1.02, "head": 1.04},
	# muhtasib (market inspector): rust robe + official's shoulder mantle + belt pouch + dark low turban + staff
	"nassim": {"skin": "#8f5c36", "shoulders": 1.10, "legs": 1.04, "cloth": "#8a3a2a", "cloth2": "#2a1a12", "trousers": true, "robe": true, "tunic": true, "mantle": true, "pouch": true, "headgear": "turban2", "beard": true, "prop": "staff", "height": 1.05, "build": 1.12, "head": 0.98},
}
