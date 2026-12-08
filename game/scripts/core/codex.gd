class_name Codex
extends RefCounted
## V4.3 codex: glossary entries unlocked by discovery (era visits). Pure data, no UI.

const ENTRIES: Array[Dictionary] = [
	{"id": "nile", "title": "النيل", "text": "شريان الحياة؛ على ضفافه قامت أول المستوطنات.", "era": "prehistoric"},
	{"id": "ma_at", "title": "ماعت", "text": "مفهوم العدل والنظام عند المصريين القدماء.", "era": "pharaonic"},
	{"id": "papyrus", "title": "البردي", "text": "نبات نهري صُنع منه أقدم ورق للكتابة.", "era": "pharaonic"},
	{"id": "azhar", "title": "الأزهر", "text": "جامع ومدرسة أسسها الفاطميون في القاهرة (970م تقريباً).", "era": "fatimid"},
	{"id": "dinar", "title": "الدينار", "text": "عملة ذهبية تداولها تجار القاهرة الفاطمية.", "era": "fatimid"},
]

## V4.4: where each entry's facts come from (shown under the entry).
const SOURCES := {
	"nile": "متحف الحضارة المصرية، قسم ما قبل التاريخ",
	"ma_at": "المتحف المصري، نصوص كتاب الموتى",
	"papyrus": "بردية وادي الجرف (أقدم بردية معروفة، عهد خوفو)",
	"azhar": "المقريزي، المواعظ والاعتبار",
	"dinar": "دار الضرب الفاطمية، المقريزي",
}


static func source_of(id: String) -> String:
	return SOURCES.get(id, "")

var unlocked: Array[String] = []


static func entry(id: String) -> Dictionary:
	for e in ENTRIES:
		if e["id"] == id:
			return e
	return {}


func unlock(id: String) -> bool:
	if unlocked.has(id) or entry(id).is_empty():
		return false
	unlocked.append(id)
	return true


func unlock_era(era_id: String) -> int:
	var n := 0
	for e in ENTRIES:
		if e["era"] == era_id and unlock(e["id"]):
			n += 1
	return n


func visible_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in ENTRIES:
		if unlocked.has(e["id"]):
			out.append(e)
	return out


func to_dict() -> Dictionary:
	return {"unlocked": unlocked}


func from_dict(d: Dictionary) -> void:
	unlocked.assign(SaveSafe.strs(d.get("unlocked", [])))
