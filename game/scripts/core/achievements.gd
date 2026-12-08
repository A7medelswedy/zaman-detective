class_name Achievements
extends RefCounted
## V20 badges tied to the game's theme (detective craft, respect for the era). Pure code: the case engine and the
## player's actions decide them; nothing here is judged by the AI. Checked when an era's main case is solved.

const DEFS: Array[Dictionary] = [
	{"id": "no_phone", "title": "ابن عصره", "desc": "حلّيت قضية من غير ما تطلّع الموبايل ولا مرة."},
	{"id": "sharp_eye", "title": "عين صقر", "desc": "حلّيت قضية من غير ولا اتهام غلط."},
	{"id": "all_lies", "title": "كاشف الكدب", "desc": "كشفت كل كدبة في القضية قبل ما تتّهم."},
	{"id": "smart_asker", "title": "لسان ذكي", "desc": "لقيت كل الأسئلة الذكية في عصر واحد."},
	{"id": "time_walker", "title": "محقق كل العصور", "desc": "حلّيت التلات قضايا الكبيرة من غير موبايل ولا اتهام غلط."},
]

var unlocked: Array[String] = []
var phone_eras: Dictionary = {}  # era -> true once the phone was shown there
var wrong_eras: Dictionary = {}  # era -> true once an accusation there was wrong
var clean_solved: Dictionary = {}  # era -> true when solved with no phone and no wrong accusation


static func def(id: String) -> Dictionary:
	for d: Dictionary in DEFS:
		if d["id"] == id:
			return d
	return {}


func used_phone(era_id: String) -> void:
	phone_eras[era_id] = true


func accused_wrong(era_id: String) -> void:
	wrong_eras[era_id] = true


func _unlock(id: String, out: Array[String]) -> void:
	if id not in unlocked:
		unlocked.append(id)
		out.append(id)


## Called once the era's main case is solved. Returns the ids unlocked just now.
func on_solved(era_id: String, engine: CaseEngine, smart: SmartQuestions = null) -> Array[String]:
	var out: Array[String] = []
	var no_phone := not phone_eras.has(era_id)
	var no_wrong := not wrong_eras.has(era_id)
	if no_phone:
		_unlock("no_phone", out)
	if no_wrong:
		_unlock("sharp_eye", out)
	var lies := (engine.case_data.get("lies", []) as Array).size()
	if lies > 0 and engine.broken_lies.size() >= lies:
		_unlock("all_lies", out)
	if smart != null:
		var c := smart.count_in(era_id)
		if c.y > 0 and c.x >= c.y:
			_unlock("smart_asker", out)
	if no_phone and no_wrong:
		clean_solved[era_id] = true
	if clean_solved.size() >= 3:
		_unlock("time_walker", out)
	return out


## One line per badge for the end card / notebook.
static func lines(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id in ids:
		var d := def(str(id))
		if not d.is_empty():
			out.append("إنجاز «%s»: %s" % [d["title"], d["desc"]])
	return out


func to_dict() -> Dictionary:
	return {"unlocked": unlocked.duplicate(), "phone": phone_eras.keys(), "wrong": wrong_eras.keys(),
		"clean": clean_solved.keys()}


func from_dict(d: Dictionary) -> void:
	unlocked.assign(SaveSafe.strs(d.get("unlocked", [])))
	phone_eras.clear()
	wrong_eras.clear()
	clean_solved.clear()
	for k in SaveSafe.strs(d.get("phone", [])):
		phone_eras[k] = true
	for k in SaveSafe.strs(d.get("wrong", [])):
		wrong_eras[k] = true
	for k in SaveSafe.strs(d.get("clean", [])):
		clean_solved[k] = true
