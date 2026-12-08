class_name Confront
extends RefCounted
## Confront a liar with a clue. Pure deterministic rule; the LLM never decides.


## True iff the clue is owned and contradicts the lie. Side effects on the engine.
static func attempt(engine: CaseEngine, lie_id: String, clue_id: String) -> bool:
	var lie := engine.get_lie(lie_id)
	var clue := engine.get_clue(clue_id)
	var ok: bool = (
		not lie.is_empty()
		and not clue.is_empty()
		and clue_id in engine.owned_clues
		and lie_id in clue.get("contradicts", [])
	)
	GameState.brain.on_confront(str(lie.get("npc_id", "")), lie_id, ok, engine)  # V16.2 meters
	if not ok:
		engine.suspicion += 1
		return false
	engine.mark_lie_broken(lie_id)

	# Emit era-specific echo tags
	_emit_echo_on_lie_broken(engine, lie_id)
	return true


static func _emit_echo_on_lie_broken(engine: CaseEngine, lie_id: String) -> void:
	var era := str(engine.case_data.get("era", ""))
	match era:
		"prehistoric":
			if lie_id == "l_tita_gathering":
				GameState.add_timeline_event("lie_broken", ["prehistoric:tita_confessed"])  # V19: era-prefixed like every echo flag
		"_":
			pass
