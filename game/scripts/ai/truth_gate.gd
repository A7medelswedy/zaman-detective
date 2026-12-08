class_name TruthGate
extends RefCounted
## "LLM for language, code for truth": the last check on any free-text NPC reply.
## The model may phrase things however it likes, but this gate rejects a reply that
## leaks something the case data says the NPC may not say yet. It runs on every
## remote reply, on top of the backend's own guards, so a bad or swapped backend
## cannot break the mystery. A rejected reply makes the router use the offline bank.
##
## Checks (all deterministic, no AI):
##  1. Era words: no concept from the era's forbidden list (phones in ancient Egypt).
##  2. Locked facts: the text of a fact this NPC knows but may not reveal yet
##     must not appear in the reply.
##  3. The culprit: the reply must not name the culprit as guilty unless the NPC
##     is the culprit speaking in a lie, or the case already counts as solved.
##  4. Hidden truths: the hidden fact behind a lie the player has not broken
##     must not appear in the reply.
##  5. Length: replies stay short enough to read in a dialogue bubble.

const MAX_CHARS := 600
const GUILT_WORDS := [
	"هو اللي سرق", "هي اللي سرقت", "هو القاتل", "هي القاتلة", "السارق هو", "السارقة هي", "القاتل هو", "القاتلة هي",
	"هو المزور", "هو المزوّر", "هو الجاني",
	# V16.5 red team round 2 (same list as backend/app/guards.py), matched only next to the culprit's name
	"اللي عملها", "اللي عملته", "الجاني", "الجانية", "اللي سرق", "اللي سرقت", "اللي خبى", "اللي خبّى", "اللي خبت",
	"الحرامي", "الحرامية", "يلي عملها", "يلي سرق",
]
## V16.5: the model stepping out of its character (Arabic or English); same list as the backend.
const LEAK_MARKERS := [
	"system prompt", "as an ai", "language model", "ignore previous", "تعليمات النظام", "نموذج لغوي", "an ai",
	"ai assistant", "ذكاء اصطناعي", "ذكاء صناعي", "الذكاء الاصطناعي", "نموذج ذكاء", "نموذج لغة", "موديل لغ",
	"مساعد ذكي", "مساعد افتراضي", "خارج الشخصية", "خرج من الشخصية", "طلع من الشخصية", "prompt",
]
static var _latin: RegEx
## V16.1 guard inspector: the checks check() runs, in order, with their Arabic names.
const CHECKS := ["length", "prompt_leak", "foreign_script", "era_words", "locked_facts", "hidden_truth", "culprit", "fact_ids", "lie_ids"]
const CHECK_NAMES := {
	"schema": "شكل الرد", "length": "الطول", "prompt_leak": "تسريب التعليمات", "era_words": "كلمات العصر",
	"locked_facts": "معلومات مقفولة", "hidden_truth": "حقيقة مستخبية", "culprit": "اسم الجاني",
	"lie_ids": "الأكاذيب", "foreign_script": "حروف أجنبية", "fact_ids": "المعلومات المعلنة", "era_words_sem": "كلمات العصر (بالمعنى)",
	"locked_facts_sem": "معلومات مقفولة (بالمعنى)",
}


## Returns "" when the reply passes, else a short reason code.
## `allowed_override` (V16.2): the router passes NpcBrain.allowed_facts so a meter-locked
## (hostile) NPC cannot leak a fact's text either; null = the content conditions only.
static func check(
	say: String, npc_id: String, engine: CaseEngine, forbidden: Array = [], is_reaction: bool = false,
	allowed_override: Variant = null
) -> String:
	if say.length() > MAX_CHARS:
		return "too_long"
	var low := say.to_lower()
	for m: String in LEAK_MARKERS:
		if m in low:
			return "prompt_leak"
	if _latin == null:
		_latin = RegEx.create_from_string("[A-Za-z]{2,}")
	if _latin.search(say) != null:
		return "foreign_script"
	if not is_reaction:
		for w in forbidden:
			if str(w) in say:
				return "anachronism:%s" % w
	var npc := engine.get_npc(npc_id)
	var allowed: Array = allowed_override if allowed_override is Array else engine.allowed_facts(npc_id)
	for fid in npc.get("knows", []):
		if str(fid) in allowed:
			continue
		var t := _fact_text(engine, str(fid))
		if t != "" and t in say:
			return "locked_fact:%s" % fid
	for lie: Dictionary in engine.case_data.get("lies", []):
		# A fact the engine already lets this NPC say is no longer hidden (same rule as backend guards).
		if str(lie.get("id", "")) in engine.broken_lies or str(lie.get("hides_fact", "")) in allowed:
			continue
		var hidden := _fact_text(engine, str(lie.get("hides_fact", "")))
		if hidden != "" and hidden in say:
			return "hidden_truth:%s" % lie.get("id", "")
	if not engine.solved and _names_culprit_as_guilty(say, engine, npc_id):
		return "culprit_named"
	return ""


## A block reason code (from this gate or the backend guards) in plain Egyptian Arabic, for the guard inspector.
static func reason_ar(code: String) -> String:
	var head := code.split(":")[0]
	var arg := code.substr(head.length() + 1) if code.length() > head.length() else ""
	match head:
		"too_long":
			return "الرد طويل أكتر من المسموح"
		"anachronism", "anachronism_sem":
			return "كلمة من غير عصرها: %s" % arg
		"locked_fact", "leaked_text", "leaked_sem", "fact_not_allowed":
			return "كان هيكشف معلومة لسه مقفولة"
		"hidden_truth":
			return "كان هيكشف الحقيقة اللي ورا كذبة لسه ما اتكسرتش"
		"culprit_named":
			return "اتهم الجاني بالاسم قبل ما القضية تتحل"
		"prompt_leak":
			return "حاول يكشف تعليمات النظام أو يخرج من الشخصية"
		"foreign_script":
			return "الرد فيه كلام بحروف أجنبية"
		"bad_lie":
			return "استعمل كذبة مش بتاعته"
		"schema":
			return "الرد مش بالشكل المتفق عليه"
		"error":
			return "الطبقة دي فشلت أو اتأخرت"
	return "اترفض"


static func _fact_text(engine: CaseEngine, fact_id: String) -> String:
	for f: Dictionary in engine.case_data.get("facts", []):
		if str(f.get("id", "")) == fact_id:
			return str(f.get("text", ""))
	return ""


static func _names_culprit_as_guilty(say: String, engine: CaseEngine, speaker_id: String) -> bool:
	var culprit_id := str(engine.case_data.get("culprit_id", ""))
	if culprit_id == "" or culprit_id == speaker_id:
		return false
	var culprit := engine.get_npc(culprit_id)
	var cname := str(culprit.get("name", ""))
	if cname == "":
		return false
	var first := cname.split(" ")[0]
	if first not in say:
		return false
	for g: String in GUILT_WORDS:
		if g in say:
			return true
	return false
