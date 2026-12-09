class_name CourtEngine
extends RefCounted
## Deterministic trial engine (V3.2). Code decides admissibility, procedure and the verdict;
## the LLM may only phrase the court's lines. Data comes from case["trial"] (see validator.check_trial).
##
## Procedure: each action belongs to a step (swear -> "oath", present -> "evidence",
## argue_loophole -> "argument"); a step may only be entered once its `requires` steps are done.
## Two ways to win: CONVENTIONAL (every element proven by admissible evidence)
## or LOOPHOLE (a legal technicality whose required clues the player holds).

const STEP_OATH := "oath"
const STEP_EVIDENCE := "evidence"
const STEP_ARGUMENT := "argument"

var trial: Dictionary = {}
var owned_clues: Array[String] = []
var steps_done: Array[String] = []
var sworn: Array[String] = []
var presented: Array[String] = []  # admitted clue ids
var excluded: Array[String] = []  # rejected clue ids
var loophole_won: String = ""
# V3.8: role, cross-examination, objections, strikes, coerced/forged evidence
var role: String = "prosecution"  # prosecution | defense
var coerced_npcs: Array[String] = []  # testimony taken with the Ring of Truth
var forged_detected: Array[String] = []  # clue ids detected as forged
var broken: Array[String] = []  # statement ids contradicted
var pressed: Array[String] = []
var struck: Array[String] = []  # opposing exhibit ids removed by a sustained objection
var strikes: int = 0


## key = "trial" (default) or "defense_trial"; coerced/forged come from ItemEngine (may be empty).
static func from_case(case_data: Dictionary, owned: Array, key: String = "trial",
		coerced: Array = [], forged: Array = []) -> CourtEngine:
	var c := CourtEngine.new()
	c.trial = case_data.get(key, {})
	c.role = str(c.trial.get("role", "prosecution"))
	for id in owned:
		c.owned_clues.append(str(id))
	for n in coerced:
		c.coerced_npcs.append(str(n))
	for f in forged:
		c.forged_detected.append(str(f))
	return c


## V24: the case's judge ({npc, ask_ar}) from its trial (or defense trial). {} = no court in this case.
static func judge_of(case_data: Dictionary) -> Dictionary:
	for k in ["trial", "defense_trial"]:
		var j: Variant = (case_data.get(k, {}) as Dictionary).get("judge", {})
		if j is Dictionary and str((j as Dictionary).get("npc", "")) != "":
			return j
	return {}


## V24: true when this NPC presides over the case's court (the player walks to them to open it).
static func is_judge(case_data: Dictionary, npc_id: String) -> bool:
	return npc_id != "" and str(judge_of(case_data).get("npc", "")) == npc_id


func max_strikes() -> int:
	return int(trial.get("max_strikes", 3))


func is_defense() -> bool:
	return role == "defense"


func has_trial() -> bool:
	return not trial.is_empty()


func _step(id: String) -> Dictionary:
	for s: Dictionary in trial.get("procedure", []):
		if s.get("id") == id:
			return s
	return {}


## {ok, error}. A step missing from the procedure is always allowed.
func _enter(step_id: String) -> Dictionary:
	var s := _step(step_id)
	if not s.is_empty():
		for r in s.get("requires", []):
			if str(r) not in steps_done:
				return {"ok": false, "error": "procedure: '%s' must come first" % r}
	if step_id not in steps_done:
		steps_done.append(step_id)
	return {"ok": true, "error": ""}


func open_session() -> Dictionary:
	return _enter("open")


## Have a witness take the oath (cures unsworn testimony).
func swear(npc_id: String) -> Dictionary:
	var r := _enter(STEP_OATH)
	if not r["ok"]:
		return r
	if npc_id not in sworn:
		sworn.append(npc_id)
	return r


func _rule_for(clue_id: String) -> Dictionary:
	for r: Dictionary in trial.get("evidence_rules", []):
		if r.get("clue") == clue_id:
			return r
	return {}


## Why a clue is inadmissible right now ("" = admissible).
func inadmissible_reason(clue_id: String) -> String:
	if clue_id in forged_detected:
		return "الدليل ده مزوَّر واتكشف تزويره"
	var r := _rule_for(clue_id)
	if r.is_empty():
		return ""
	var who := str(r.get("needs_oath", ""))
	if who != "" and who in coerced_npcs and not _corroborated(clue_id):
		return "الشهادة دي اتاخدت بالإكراه (خاتم الحقيقة) ومحتاجة دليل تاني يسندها"
	if r.get("inadmissible", false):
		return str(r.get("reason_ar", "دليل مرفوض"))
	var oath := str(r.get("needs_oath", ""))
	if oath != "" and oath not in sworn:
		return str(r.get("reason_ar", "شهادة غير محلّفة"))
	return ""


## A coerced testimony counts only once some other non-coerced clue was admitted.
func _corroborated(clue_id: String) -> bool:
	for p in presented:
		if p != clue_id:
			var w := str(_rule_for(p).get("needs_oath", ""))
			if w == "" or w not in coerced_npcs:
				return true
	return false


## Present a clue as evidence. {ok, admitted, reason, error}.
func present(clue_id: String) -> Dictionary:
	if clue_id not in owned_clues:
		return {"ok": false, "admitted": false, "reason": "", "error": "you do not hold this clue"}
	var r := _enter(STEP_EVIDENCE)
	if not r["ok"]:
		return {"ok": false, "admitted": false, "reason": "", "error": r["error"]}
	var why := inadmissible_reason(clue_id)
	if why != "":
		if clue_id not in excluded:
			excluded.append(clue_id)
		return {"ok": true, "admitted": false, "reason": why, "error": ""}
	excluded.erase(clue_id)
	if clue_id not in presented:
		presented.append(clue_id)
	return {"ok": true, "admitted": true, "reason": "", "error": ""}


func element_proven(element: Dictionary) -> bool:
	for c in element.get("proven_by", []):
		if str(c) in presented:
			return true
	if not is_defense():
		for st: Dictionary in statements():
			if st.get("element") == element.get("id") and str(st["id"]) in broken:
				return true
	return false


## Defense: an element still stands while an unstruck exhibit or an unbroken statement supports it.
func element_standing(element: Dictionary) -> bool:
	var eid = element.get("id")
	for ex: Dictionary in trial.get("prosecution_evidence", []):
		if ex.get("element") == eid and str(ex["id"]) not in struck:
			return true
	for st: Dictionary in statements():
		if st.get("element") == eid and str(st["id"]) not in broken:
			return true
	return false


func standing_elements() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in trial.get("elements", []):
		if element_standing(e):
			out.append(str(e.get("id", "")))
	return out


## Numbered statements of the cross-examination (the number shown is index + 1).
func statements() -> Array:
	return trial.get("statements", [])


func _statement(sid: String) -> Dictionary:
	for st: Dictionary in statements():
		if st.get("id") == sid:
			return st
	return {}


## Press a statement ("ask more"). Safe, no strike. {ok, text_ar, error}
func press(sid: String) -> Dictionary:
	var st := _statement(sid)
	if st.is_empty():
		return {"ok": false, "text_ar": "", "error": "unknown statement"}
	var r := _enter("cross")
	if not r["ok"]:
		return {"ok": false, "text_ar": "", "error": r["error"]}
	if sid not in pressed:
		pressed.append(sid)
	return {"ok": true, "text_ar": str(st.get("press_ar", "")), "error": ""}


## Present a held clue against a statement. Wrong or inadmissible evidence costs a strike.
## {ok, broken, text_ar, error, strikes}
func contradict(sid: String, clue_id: String) -> Dictionary:
	var st := _statement(sid)
	var fail := {"ok": false, "broken": false, "text_ar": "", "error": "", "strikes": strikes}
	if st.is_empty():
		fail["error"] = "unknown statement"
		return fail
	if clue_id not in owned_clues:
		fail["error"] = "you do not hold this clue"
		return fail
	var r := _enter("cross")
	if not r["ok"]:
		fail["error"] = r["error"]
		return fail
	var why := inadmissible_reason(clue_id)
	if why != "":
		strikes += 1
		return {"ok": true, "broken": false, "text_ar": why, "error": "", "strikes": strikes}
	if clue_id in st.get("contradicted_by", []):
		if sid not in broken:
			broken.append(sid)
		return {"ok": true, "broken": true, "text_ar": str(st.get("broken_ar", "التناقض ثابت!")), "error": "", "strikes": strikes}
	strikes += 1
	return {"ok": true, "broken": false, "text_ar": str(st.get("wrong_ar", "الدليل ده مايناقضش الأقوال دي")), "error": "", "strikes": strikes}


## Defense: object to an opposing exhibit. Sustained when its clue is inadmissible (oath not taken,
## forged, coerced, wrong jurisdiction); otherwise overruled and costs a strike.
## {ok, sustained, text_ar, error, strikes}
func object_to(exhibit_id: String) -> Dictionary:
	var ex: Dictionary = {}
	for e: Dictionary in trial.get("prosecution_evidence", []):
		if e.get("id") == exhibit_id:
			ex = e
	var fail := {"ok": false, "sustained": false, "text_ar": "", "error": "", "strikes": strikes}
	if ex.is_empty():
		fail["error"] = "unknown exhibit"
		return fail
	var r := _enter("cross")
	if not r["ok"]:
		fail["error"] = r["error"]
		return fail
	var cid := str(ex.get("clue", ""))
	var why := ""
	if cid != "":
		why = inadmissible_reason(cid)
		var rule := _rule_for(cid)
		if why == "" and str(rule.get("needs_oath", "")) != "":
			why = str(rule.get("reason_ar", "شهادة غير محلّفة"))  # the other side's witness is not sworn by us
	if why != "":
		if exhibit_id not in struck:
			struck.append(exhibit_id)
		return {"ok": true, "sustained": true, "text_ar": "اعتراض مقبول: " + why, "error": "", "strikes": strikes}
	strikes += 1
	return {"ok": true, "sustained": false, "text_ar": "اعتراض مرفوض: الدليل ده سليم قانونياً", "error": "", "strikes": strikes}


func unproven_elements() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in trial.get("elements", []):
		if not element_proven(e):
			out.append(str(e.get("id", "")))
	return out


func _loophole(id: String) -> Dictionary:
	for l: Dictionary in trial.get("loopholes", []):
		if l.get("id") == id:
			return l
	return {}


## Argue a legal technicality. {ok, valid, text_ar, error}.
func argue_loophole(loophole_id: String) -> Dictionary:
	var l := _loophole(loophole_id)
	if l.is_empty():
		return {"ok": false, "valid": false, "text_ar": "", "error": "unknown loophole"}
	var r := _enter(STEP_ARGUMENT)
	if not r["ok"]:
		return {"ok": false, "valid": false, "text_ar": "", "error": r["error"]}
	for c in l.get("requires_clues", []):
		if str(c) not in owned_clues:
			return {"ok": true, "valid": false, "text_ar": str(l.get("fail_ar", "الحجة ضعيفة")), "error": ""}
	loophole_won = loophole_id
	return {"ok": true, "valid": true, "text_ar": str(l.get("text_ar", "")), "error": ""}


## Final ruling, computed by code only.
## prosecution: convicted | dismissed | insufficient. defense: acquitted | convicted (the innocent is lost) | dismissed.
func verdict() -> Dictionary:
	if loophole_won != "":
		return {"outcome": "dismissed", "path": "loophole", "missing": []}
	if strikes >= max_strikes():
		return {"outcome": "convicted" if is_defense() else "insufficient", "path": "strikes", "missing": []}
	if is_defense():
		var standing := standing_elements()
		if not trial.get("elements", []).is_empty() and standing.is_empty():
			return {"outcome": "acquitted", "path": "conventional", "missing": []}
		return {"outcome": "convicted", "path": "defense_failed", "missing": standing}
	var missing := unproven_elements()
	if not trial.get("elements", []).is_empty() and missing.is_empty():
		return {"outcome": "convicted", "path": "conventional", "missing": []}
	return {"outcome": "insufficient", "path": "", "missing": missing}
