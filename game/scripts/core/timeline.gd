class_name Timeline
extends RefCounted
## Manages butterfly echoes across eras.
## Reads echo_hooks from era JSONs and applies effects when entering an era.

signal echo_applied(era: String, effect: Dictionary)

var era_hooks: Dictionary = {}  # era_id -> Array[echo_hook]
var active_flags: Array[String] = []
var legends: Dictionary = {}  # npc_id -> legend text seed from earlier eras


func _init() -> void:
	_load_all_hooks()


func _load_all_hooks() -> void:
	var eras = ["prehistoric", "pharaonic", "fatimid"]
	for era in eras:
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		var hooks: Array = d.get("echo_hooks", [])
		if hooks.size() > 0:
			era_hooks[era] = hooks


## Call when entering a new era. Returns array of applied effects for UI/inner voice.
func apply_echoes(era_id: String, flags: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hooks: Array = era_hooks.get(era_id, [])
	for hook in hooks:
		var when: String = hook.get("when", "")
		if when in flags:
			for effect in hook.get("effects", []):
				_apply_effect(effect, era_id)
				out.append(effect)
				echo_applied.emit(era_id, effect)
	return out


func _apply_effect(effect: Dictionary, era_id: String) -> void:
	var type: String = effect.get("type", "")
	match type:
		"flag":
			var flag: String = effect.get("flag", "")
			if flag not in active_flags:
				active_flags.append(flag)
		"legend":
			## Legend seeds: shown as an echo on arrival (and usable as NPC prompt seed).
			var seed_text: String = effect.get("text_seed", "")
			if seed_text != "":
				legends[str(effect.get("npc", ""))] = seed_text
		"trust":
			var npc: String = effect.get("npc", "")
			var delta: int = int(effect.get("delta", 0))
			if npc != "" and GameState.engine.trust.has(npc):
				GameState.engine.trust[npc] += delta
		"clue":
			var clue_id: String = effect.get("clue_id", "")
			if clue_id != "":
				GameState.engine._grant_clue(clue_id)
		_:
			pass


## Get all active flags (for state hash)
func get_flags() -> Array[String]:
	return active_flags.duplicate()


## Add a flag from a previous era's choice (called when choice is made)
func add_flag(flag: String) -> void:
	if flag not in active_flags:
		active_flags.append(flag)
	## Immediately apply any hooks in current era that match
	var effects := apply_echoes(GameState.current_era, [flag])
	for e in effects:
		echo_applied.emit(GameState.current_era, e)