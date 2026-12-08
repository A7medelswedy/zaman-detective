class_name SideCases
extends RefCounted
## V4.4 side cases (3 per era) + legacy/descendants lines. Pure data/logic, no UI.
## A side case is a small multiple-choice puzzle; the answer is data, never decided by the LLM.
## Solving it earns faction trust and sets a legacy flag that later eras show as "descendants".

const CASES: Array[Dictionary] = [
	{"id": "s_pre_1", "era": "prehistoric", "title": "الصيد الضايع", "premise": "فخ الصيد اتكسر للمرة التانية. مين اللي بيكسره؟",
	"options": ["حيوان بري", "صياد غيران", "الريح"], "answer": 1, "faction": "hunters", "flag": "side_pre_trap"},
	{"id": "s_pre_2", "era": "prehistoric", "title": "الثمار المرّة", "premise": "الأطفال تعبوا بعد ثمار جمعتها القبيلة. إيه السبب؟",
	"options": ["ثمار غير ناضجة", "ماء النهر", "حجر النار"], "answer": 0, "faction": "gatherers", "flag": "side_pre_fruit"},
	{"id": "s_pre_3", "era": "prehistoric", "title": "رسمة الكهف", "premise": "حد رسم على حيطة الكهف علامة جديدة. لمين تشير؟",
	"options": ["للغريب", "للقمر", "للنهر"], "answer": 2, "faction": "gatherers", "flag": "side_pre_paint"},
	{"id": "s_pha_1", "era": "pharaonic", "title": "الجعارين المنسيّة", "premise": "جعارين الحماية ناقصة من ورشة النقش. من أخذها؟",
	"options": ["صبي الورشة", "كاهن المعبد", "تاجر غريب"], "answer": 0, "faction": "artisans", "flag": "side_pha_scarab"},
	{"id": "s_pha_2", "era": "pharaonic", "title": "قربان متأخر", "premise": "قربان الصباح وصل متأخرًا يومين. ما السبب؟",
	"options": ["فيضان عطّل القارب", "سرقة", "نسيان"], "answer": 0, "faction": "priests", "flag": "side_pha_offering"},
	{"id": "s_pha_3", "era": "pharaonic", "title": "ختم الميزان", "premise": "ميزان الغلال يعطي وزنًا ناقصًا. كيف تتأكد؟",
	"options": ["تعاير بوزن المعبد", "تسأل التاجر", "تتجاهل"], "answer": 0, "faction": "artisans", "flag": "side_pha_scale"},
	{"id": "s_fat_1", "era": "fatimid", "title": "كتاب الوراق", "premise": "كتاب نادر اختفى من دكان الوراق. أين تبحث أولًا؟",
	"options": ["عند المجلّد", "في الأزهر", "في الخان"], "answer": 0, "faction": "scholars", "flag": "side_fat_book"},
	{"id": "s_fat_2", "era": "fatimid", "title": "توابل مغشوشة", "premise": "توابل الخان مخلوطة بنشا. كيف تكشفها؟",
	"options": ["تذوّب في الماء", "تشمّ فقط", "تسأل البائع"], "answer": 0, "faction": "merchants", "flag": "side_fat_spice"},
	{"id": "s_fat_3", "era": "fatimid", "title": "فانوس الليل", "premise": "فانوس الحارة ينطفئ كل ليلة. ما السبب؟",
	"options": ["زيت مخفّف", "ريح", "سحر"], "answer": 0, "faction": "merchants", "flag": "side_fat_lantern"},
]

## Descendant/legacy lines: shown in a later era when a flag from an earlier era is set.
const LEGACY: Array[Dictionary] = [
	{"flag": "side_pre_trap", "era": "pharaonic", "text": "أحفاد الصيادين القدامى يحرسون حدود المعبد ويذكرون «الفخ المكسور»."},
	{"flag": "side_pre_fruit", "era": "pharaonic", "text": "أحفاد الجامعين يزرعون الحقول ويحفظون أي الثمار تُؤكل."},
	{"flag": "side_pre_paint", "era": "pharaonic", "text": "علامة الكهف صارت رمزًا منقوشًا على جدار المعبد."},
	{"flag": "side_pha_scarab", "era": "fatimid", "text": "جعارين النقاشين القدامى تُباع كتمائم في سوق الفسطاط."},
	{"flag": "side_pha_offering", "era": "fatimid", "text": "الناس في القاهرة ما زالوا يحتفلون بعيد وفاء النيل."},
	{"flag": "side_pha_scale", "era": "fatimid", "text": "المحتسب يعاير الموازين بميزان مختوم على نهج المعبد."},
]

var solved: Array[String] = []


static func case_by_id(id: String) -> Dictionary:
	for c in CASES:
		if c["id"] == id:
			return c
	return {}


static func cases_for_era(era_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CASES:
		if c["era"] == era_id:
			out.append(c)
	return out


## Returns true if correct (first time only). Correct: +1 trust to the faction and sets the flag.
func solve(id: String, choice: int, rumors: Rumors, timeline: Timeline = null) -> bool:
	var c := case_by_id(id)
	if c.is_empty() or solved.has(id) or int(c["answer"]) != choice:
		return false
	solved.append(id)
	rumors.change_trust(c["faction"], 1)
	if timeline != null:
		timeline.add_flag(c["flag"])
	return true


func is_solved(id: String) -> bool:
	return solved.has(id)


## Legacy lines visible in era_id given the active flags.
static func legacy_lines(era_id: String, flags: Array) -> Array[String]:
	var out: Array[String] = []
	for l in LEGACY:
		if l["era"] == era_id and flags.has(l["flag"]):
			out.append(l["text"])
	return out


func text_for(era_id: String, flags: Array) -> String:
	var lines: PackedStringArray = ["أسئلة الناس:"]
	for c in cases_for_era(era_id):
		lines.append("• %s%s" % [c["title"], " [+]" if is_solved(c["id"]) else ""])
	var legacy := legacy_lines(era_id, flags)
	if not legacy.is_empty():
		lines.append("")
		lines.append("الإرث والأحفاد:")
		for t in legacy:
			lines.append("• " + t)
	return "\n".join(lines)


func to_dict() -> Dictionary:
	return {"solved": solved}


func from_dict(d: Dictionary) -> void:
	solved.assign(SaveSafe.strs(d.get("solved", [])))  # V17.4
