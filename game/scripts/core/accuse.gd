class_name Accuse
extends RefCounted
## Final accusation: culprit and motive must both match the case data.


## V20: the player must have SOME grounds before accusing: a broken lie or three clues. Code-owned rule.
static func has_grounds(engine: CaseEngine) -> bool:
	return engine != null and (not engine.broken_lies.is_empty() or engine.owned_clues.size() >= 3)


## Returns {correct, culprit_ok, motive_ok}.
static func attempt(engine: CaseEngine, culprit_id: String, motive_id: String) -> Dictionary:
	var culprit_ok: bool = culprit_id == str(engine.case_data.get("culprit_id", "<none>"))
	var motive_ok: bool = motive_id == str(engine.case_data.get("motive_id", "<none>"))
	var correct := culprit_ok and motive_ok
	if not engine.get_npc(culprit_id).is_empty():
		GameState.brain.on_accused(culprit_id, correct, engine)  # V16.2: a wrong accusation costs trust
	if correct:
		engine.solved = true
		GameState.case_board.mark_solved(str(engine.case_data.get("id", "")))
		# Only the era's main case echoes into later eras; side cases stay local.
		if str(engine.case_data.get("kind", "main")) != "main":  # V19: a solved side case counts as mercy
			GameState.timeline_manager.add_flag("side_case:%s" % str(engine.case_data.get("id", "")))
		if str(engine.case_data.get("kind", "main")) == "main":
			var era_id := str(engine.case_data.get("era", ""))
			GameState.add_timeline_event("case_solved", ["echo:%s" % era_id])
			_emit_echo_on_solved(engine, culprit_id, motive_id)
	var ending := LearningReport.ending_id(engine, culprit_id)
	return {"correct": correct, "culprit_ok": culprit_ok, "motive_ok": motive_ok, "ending": ending, "ending_text": LearningReport.ending_text(ending), "report_path": _save_report(engine, culprit_id)}


## Educator mode: the learning report is saved as a readable Markdown file a teacher can open or print.
static func _save_report(engine: CaseEngine, accused_id: String) -> String:
	var era_id := str(engine.case_data.get("era", engine.era_id))
	var era := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	if era.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute("user://reports")
	var path := "user://reports/%s.md" % str(engine.case_data.get("id", era_id))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(LearningReport.build(engine, era, accused_id))
	return path


static func _emit_echo_on_solved(engine: CaseEngine, culprit_id: String, motive_id: String) -> void:
	## Echo tags consumed by later eras' echo_hooks. Deterministic, code-owned.
	var era := str(engine.case_data.get("era", ""))
	if era == "prehistoric":
		# Solving the case keeps the fire alive -> the fire legend.
		GameState.add_timeline_event("case_solved", ["prehistoric:taught_fire"])
		# A harsh investigation (wrong confrontations) shames the culprit publicly.
		if engine.suspicion > 0:
			GameState.add_timeline_event("case_solved", ["prehistoric:shamed_culprit"])
