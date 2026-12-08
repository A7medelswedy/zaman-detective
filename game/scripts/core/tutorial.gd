class_name Tutorial
extends RefCounted
## V4.3: skippable step-by-step onboarding prompts. Pure state machine: the scene calls notify(event).
## Steps follow VISION_V2 section 5: move, talk, ask, notebook, clue, confront, accuse.

signal step_changed(index: int)
signal finished

const STEPS: Array[Dictionary] = [
	{"event": "moved", "text": "اتحرك بـ WASD أو الأسهم (Shift للجري)"},
	{"event": "talked", "text": "قرّب من شخص واضغط E عشان تكلمه"},
	{"event": "asked", "text": "اسأله: اكتب سؤال أو اختار من الأسئلة المقترحة. كل ردّ يتراجع بالكود قبل ما تشوفه"},
	{"event": "clue", "text": "افحص حاجة حواليك بـ E وهات دليل. الدليل هو اللي بيثبت الحقيقة"},
	{"event": "notebook", "text": "افتح الدفتر بزرّ N: الدليل اللي لقيته دخل لوحة القضية"},
	{"event": "confront", "text": "استنتاج: واجه الكدبة. اختار الكدبة والدليل اللي بيكذّبها"},
	{"event": "accuse", "text": "افتح الدفتر واتهم الفاعل بدليله ودافعه"},
]

var index: int = 0
var active: bool = true
var _seen: Dictionary = {}  # events the player already did, in any order


## Arabic-Indic step counter.
func progress_text() -> String:
	var digits := "٠١٢٣٤٥٦٧٨٩"
	var cur := ""
	for ch in str(mini(index + 1, STEPS.size())):
		cur += digits[int(ch)]
	var tot := ""
	for ch in str(STEPS.size()):
		tot += digits[int(ch)]
	return "%s/%s" % [cur, tot]


func current() -> Dictionary:
	return STEPS[index] if active and index < STEPS.size() else {}


## Advance when the event matches the current step. Returns true if it advanced.
func notify(event: String) -> bool:
	_seen[event] = true
	if not active or index >= STEPS.size() or STEPS[index]["event"] != event:
		return false
	_advance()
	return true


func skip_step() -> void:
	if active and index < STEPS.size():
		_advance()


func skip_all() -> void:
	active = false
	index = STEPS.size()
	finished.emit()


func _advance() -> void:
	index += 1
	while index < STEPS.size() and _seen.has(STEPS[index]["event"]):
		index += 1  # already done out of order: never ask for it again
	if index >= STEPS.size():
		active = false
		finished.emit()
	else:
		step_changed.emit(index)
