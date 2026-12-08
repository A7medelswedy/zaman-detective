class_name PortraitArt
extends RefCounted
## Looks up AI-generated NPC portrait art (V8.2). Returns null when the file is missing,
## so callers fall back to the code-drawn Portrait.

const ERA_DIRS := ["shared", "prehistoric", "pharaonic", "fatimid"]
const BASE := "res://assets/art/generated/%s/portrait_%s%s.png"
## Moods that use the second ("afraid") expression image.
const AFRAID_MOODS := ["afraid", "nervous", "angry", "sad"]

const ROLE_TITLES := {
	"oba": "صيّاد", "tita": "جامعة الثمار", "mimo": "طفل القبيلة", "kabo": "كبير القبيلة",
	"sosa": "المعالجة", "ramo": "صانع الأدوات", "gaba": "الغريب",
	"senenmut": "كاتب", "neferet": "خادمة المعبد", "bata": "عامل شاب", "hori": "رئيس العمال",
	"meryt": "بائعة", "khenti": "الكاهن الأكبر", "ptahmose": "الوكيل المنافس",
	"tariq": "تاجر توابل", "umm_hamdan": "الأرملة", "ayyub": "الكاتب", "hasan": "البحّار",
	"qadi_ibrahim": "القاضي", "nassim": "المحتسب",
	"archivist": "أمين الأرشيف", "forger": "المزوّر", "player": "المحقق",
}


static func role_title(npc_id: String) -> String:
	return String(ROLE_TITLES.get(npc_id, ""))


## Texture for npc_id and mood, or null if no generated art exists.
static func texture_for(npc_id: String, mood: String = "calm") -> Texture2D:
	var suffixes: Array[String] = [""]
	if mood in AFRAID_MOODS:
		suffixes = ["_afraid", ""]
	for suffix in suffixes:
		for era in ERA_DIRS:
			var path := BASE % [era, npc_id, suffix]
			if ResourceLoader.exists(path):
				var tex := load(path) as Texture2D
				if tex:
					return tex
	return null
