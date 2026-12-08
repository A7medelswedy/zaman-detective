class_name CaseEngine
extends RefCounted
## Deterministic case logic. No AI here: facts, clues, lies and the verdict are data.

signal clue_found(clue_id: String)
signal lie_broken(lie_id: String)
signal fact_unlocked(fact_id: String)

var era_id: String = ""
var case_data: Dictionary = {}
var objects: Array = []
var forbidden_concepts: Array = []  # era words an NPC must never say (anachronisms)
var owned_clues: Array[String] = []
var broken_lies: Array[String] = []
var unlocked_facts: Array[String] = []
var recorded_statements: Array[Dictionary] = []  # {npc_id, lie_id}
var echo_flags: Array[String] = []
var trust: Dictionary = {}  # npc_id -> int
var suspicion: int = 0
var solved: bool = false


func load_era(era_json: Dictionary) -> void:
	era_id = str(era_json.get("meta", {}).get("id", ""))
	case_data = era_json.get("case", {})
	objects = era_json.get("objects", [])
	forbidden_concepts = era_json.get("forbidden_concepts", [])
	owned_clues.clear()
	broken_lies.clear()
	unlocked_facts.clear()
	recorded_statements.clear()
	suspicion = 0
	solved = false
	for npc in case_data.get("npcs", []):
		trust[npc["id"]] = int(npc.get("trust", 0))


static func load_era_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _find(arr_key: String, id: String) -> Dictionary:
	for item in case_data.get(arr_key, []):
		if item.get("id", "") == id:
			return item
	return {}


func get_npc(npc_id: String) -> Dictionary:
	return _find("npcs", npc_id)


func get_clue(clue_id: String) -> Dictionary:
	return _find("clues", clue_id)


func get_lie(lie_id: String) -> Dictionary:
	return _find("lies", lie_id)


func get_object(object_id: String) -> Dictionary:
	for o in objects:
		if o.get("id", "") == object_id:
			return o
	return {}


## Is a single condition satisfied? Same grammar as the Python side.
func condition_met(cond: String, npc_id: String = "") -> bool:
	if cond == "always":
		return true
	if cond.begins_with("after_lie_broken:"):
		return cond.substr(17) in broken_lies
	if cond.begins_with("lie_broken:"):
		return cond.substr(11) in broken_lies
	if cond.begins_with("echo:"):  # V19: echo flags live in the timeline (set by earlier eras' hooks)
		return cond in echo_flags or GameState.timeline_manager.get_flags().has(cond)
	if cond.begins_with("trust>="):
		return int(trust.get(npc_id, 0)) >= int(cond.substr(7))
	# otherwise a bare clue id
	return cond in owned_clues


func clue_available(clue_id: String) -> bool:
	var clue := get_clue(clue_id)
	if clue.is_empty():
		return false
	for req in clue.get("requires", []):  # trust>=N reads the trust of the NPC who gives the clue
		if not condition_met(str(req), str(clue.get("location_or_npc", ""))):
			return false
	return true


## Facts this NPC may reveal right now (the LLM is only given these).
func allowed_facts(npc_id: String) -> Array[String]:
	var out: Array[String] = []
	var npc := get_npc(npc_id)
	var conds: Dictionary = npc.get("reveal_conditions", {})
	for fid in npc.get("knows", []):
		if condition_met(str(conds.get(fid, "always")), npc_id):
			out.append(fid)
	return out


## Player examines an object. Returns the clue id gained ("" if none/blocked).
func examine(object_id: String) -> String:
	var clue_id := str(get_object(object_id).get("gives_clue", ""))
	return _grant_clue(clue_id)


## Player gets an NPC-sourced clue by asking that NPC.
func ask_for_clue(npc_id: String, clue_id: String) -> String:
	var clue := get_clue(clue_id)
	if clue.is_empty() or clue.get("source", "") != "npc" or clue.get("location_or_npc", "") != npc_id:
		return ""
	return _grant_clue(clue_id)


func _grant_clue(clue_id: String) -> String:
	if clue_id == "" or not clue_available(clue_id):
		return ""
	if clue_id not in owned_clues:
		owned_clues.append(clue_id)
		clue_found.emit(clue_id)
	return clue_id


## NPC reveals a fact in dialogue; only succeeds if conditions allow it.
func learn_fact(npc_id: String, fact_id: String) -> bool:
	if fact_id not in allowed_facts(npc_id):
		return false
	if fact_id not in unlocked_facts:
		unlocked_facts.append(fact_id)
		fact_unlocked.emit(fact_id)
	return true


## An NPC reply used a lie: record it in the notebook.
func record_statement(npc_id: String, lie_id: String) -> void:
	var lie := get_lie(lie_id)
	if lie.is_empty() or lie.get("npc_id", "") != npc_id:
		return
	for s in recorded_statements:
		if s["lie_id"] == lie_id:
			return
	recorded_statements.append({"npc_id": npc_id, "lie_id": lie_id})


func mark_lie_broken(lie_id: String) -> void:
	if lie_id not in broken_lies:
		broken_lies.append(lie_id)
		lie_broken.emit(lie_id)
		# Notify timeline about broken lie (may trigger echoes)
		GameState.add_timeline_event("lie_broken", [lie_id])


func add_echo_flag(flag: String) -> void:
	if flag not in echo_flags:
		echo_flags.append(flag)
		## Check if this echo hook should trigger effects in later eras
		process_echo_hook(flag)


## V19: forward a case-local echo flag to the timeline, which applies the matching echo_hooks
## of the current era (legend / trust / clue / flag effects, all data).
func process_echo_hook(flag: String) -> void:
	GameState.timeline_manager.add_flag(flag)
