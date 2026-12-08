class_name CaseBoard
extends RefCounted
## V2: an era holds several independent cases. The player picks which one to work on, in any order.
## The CaseEngine still sees ONE active case (engine.case_data), so every system that reads it keeps working.
## This class owns the per-case progress and swaps it in and out of the engine.

signal case_opened(case_id: String)
signal case_solved(case_id: String)

var cases: Array = []  # full case dictionaries; the first one is the era's main case
var all_objects: Array = []
var active_id: String = ""
var solved_ids: Array[String] = []
var _state: Dictionary = {}  # case_id -> saved progress


## Read the era file. A legacy era with a single "case" becomes a board with one case.
func load_from_era(era_json: Dictionary) -> void:
	cases.clear()
	_state.clear()
	active_id = ""
	all_objects = era_json.get("objects", [])
	var listed: Array = era_json.get("cases", [])
	if listed.is_empty():
		var single: Dictionary = era_json.get("case", {})
		if not single.is_empty():
			listed = [single]
	for i in listed.size():
		var c: Dictionary = (listed[i] as Dictionary).duplicate()
		if str(c.get("id", "")) == "":
			c["id"] = "%s_case_%d" % [str(c.get("era", "")), i]
		if str(c.get("kind", "")) == "":
			c["kind"] = "main" if i == 0 else "side"
		cases.append(c)


func case_ids() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in cases:
		out.append(str(c["id"]))
	return out


func get_case(case_id: String) -> Dictionary:
	for c: Dictionary in cases:
		if str(c["id"]) == case_id:
			return c
	return {}


func main_id() -> String:
	return str(cases[0]["id"]) if not cases.is_empty() else ""


func is_main_active() -> bool:
	return active_id == main_id()


func is_solved(case_id: String) -> bool:
	return case_id in solved_ids


## Scenario web: a case with "unlocks_after" stays locked until every listed case is solved.
## This is what chains arcs (verdict rejected -> the judge is murdered -> a successor case).
func is_locked(case_dict: Dictionary) -> bool:
	for req: String in case_dict.get("unlocks_after", []):
		if not is_solved(req):
			return true
	return false


## Arabic hint naming the first unsolved prerequisite, for the locked row on the board.
func locked_hint(case_dict: Dictionary) -> String:
	for req: String in case_dict.get("unlocks_after", []):
		if not is_solved(req):
			return "تتفتح بعد: %s" % str(get_case(req).get("title", req))
	return ""


## Objects that belong to this case: an object is part of a case when the clue it gives is one of its clues.
func objects_for(case_dict: Dictionary) -> Array:
	var clue_ids := {}
	for cl: Dictionary in case_dict.get("clues", []):
		clue_ids[str(cl["id"])] = true
	var out: Array = []
	for o: Dictionary in all_objects:
		if clue_ids.has(str(o.get("gives_clue", ""))):
			out.append(o)
	return out


## Make `case_id` the engine's active case. Progress of the one being left is saved first.
func open_case(engine: CaseEngine, case_id: String) -> bool:
	var target := get_case(case_id)
	if target.is_empty() or is_locked(target):
		return false
	if active_id != "":
		_state[active_id] = _snapshot(engine)
	active_id = case_id
	engine.case_data = target
	engine.objects = objects_for(target)
	_restore(engine, _state.get(case_id, {}))
	for npc: Dictionary in target.get("npcs", []):
		if not engine.trust.has(npc["id"]):
			engine.trust[npc["id"]] = int(npc.get("trust", 0))
	case_opened.emit(case_id)
	return true


func mark_solved(case_id: String) -> void:
	if case_id not in solved_ids:
		solved_ids.append(case_id)
		case_solved.emit(case_id)


## One row per case for the board screen. Works for the active case (live engine) and the others (saved).
func summary(engine: CaseEngine) -> Array:
	var rows: Array = []
	for c: Dictionary in cases:
		var id := str(c["id"])
		var snap: Dictionary = _snapshot(engine) if id == active_id else _state.get(id, {})
		var history: Dictionary = c.get("real_history", {})
		rows.append(
			{
				"id": id,
				"title": str(c.get("title", id)),
				"kind": str(c.get("kind", "side")),
				"tag": str(c.get("tag_ar", "القضية الرئيسية" if str(c.get("kind", "")) == "main" else "قضية فرعية")),
				"premise": str(c.get("premise", "")).strip_edges(),
				"solved": is_solved(id),
				"active": id == active_id,
				"locked": is_locked(c),
				"locked_hint": locked_hint(c) if is_locked(c) else "",
				"chained": not (c.get("unlocks_after", []) as Array).is_empty(),
				"clues_found": (snap.get("owned_clues", []) as Array).size(),
				"clues_total": (c.get("clues", []) as Array).size(),
				"history_title": str(history.get("title_ar", "")),
			}
		)
	return rows


func to_dict() -> Dictionary:
	return {"solved": solved_ids}


func from_dict(d: Dictionary) -> void:
	solved_ids.assign(SaveSafe.strs(d.get("solved", [])))


func _snapshot(engine: CaseEngine) -> Dictionary:
	return {
		"owned_clues": engine.owned_clues.duplicate(),
		"broken_lies": engine.broken_lies.duplicate(),
		"unlocked_facts": engine.unlocked_facts.duplicate(),
		"recorded_statements": engine.recorded_statements.duplicate(true),
		"suspicion": engine.suspicion,
		"solved": engine.solved,
	}


func _restore(engine: CaseEngine, snap: Dictionary) -> void:
	engine.owned_clues.assign(snap.get("owned_clues", []))
	engine.broken_lies.assign(snap.get("broken_lies", []))
	engine.unlocked_facts.assign(snap.get("unlocked_facts", []))
	engine.recorded_statements.assign(snap.get("recorded_statements", []))
	engine.suspicion = int(snap.get("suspicion", 0))
	engine.solved = bool(snap.get("solved", false))
