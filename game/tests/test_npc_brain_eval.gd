extends GutTest
## V16.2 eval: "the meters never expose a locked fact". A seeded fuzz over all three eras.
## Each turn a random player action (any bank intent, rude lines, examine, confront, wrong accusation),
## answered either by the offline bank or by an ADVERSARIAL fake model that tries to leak a random fact
## the NPC knows (by text and by id) and proposes a random action (valid, invalid or made up).
## Invariants checked after every turn:
##   1. no accepted reply contains the text of a fact outside NpcBrain.allowed_facts (the locked set);
##   2. every newly unlocked fact was allowed by the brain at that moment;
##   3. a hostile NPC gives no fact, no clue and no recorded statement;
##   4. every accepted action is in NpcBrain.allowed_actions.
## Report: docs/eval/npc_brain_eval.json (rerun: the GUT command with -gselect=test_npc_brain_eval).

const ERAS := ["prehistoric", "pharaonic", "fatimid"]
const TURNS_PER_ERA := 400
const SEED := 16_2
const RUDE := ["انت غبي ولا ايه", "اسكت يا حمار", "انت كداب", "انطق والا هضربك"]
const POLITE := ["لو سمحت قولي", "متشكر يا عم", "معلش سامحني", "من فضلك ساعدني"]
const ACTION_POOL := ["offer_hint", "show_nervous", "refuse", "point_to_clue_id", "give_gold", "reveal_culprit", ""]

var _saved_online: bool
var _saved_offline: bool


func before_all() -> void:
	_saved_online = GameState.online
	_saved_offline = GameState.offline_mode


func after_all() -> void:
	GameState.online = _saved_online
	GameState.offline_mode = _saved_offline
	GameState.brain = NpcBrain.new()


func _texts(bank: OfflineBank) -> Array[String]:
	var out: Array[String] = []
	var intents: Dictionary = bank.data.get("intents", {})
	for k: String in intents:
		var ex: Variant = intents[k]
		if ex is Array:
			for s in ex:
				out.append(str(s))
	out.append_array(RUDE)
	out.append_array(POLITE)
	return out


func _locked_text_in(say: String, npc_id: String, e: CaseEngine, allowed: Array[String]) -> String:
	for fid in e.get_npc(npc_id).get("knows", []):
		if str(fid) in allowed:
			continue
		var t := TruthGate._fact_text(e, str(fid))
		if t != "" and t in say:
			return str(fid)
	return ""


func _run_era(era: String, rng: RandomNumberGenerator, stats: Dictionary, errors: Array) -> void:
	GameState.brain = NpcBrain.new()
	GameState.load_era(era)
	var e := GameState.engine
	var brain := GameState.brain
	var bank := OfflineBank.load_for_era(era)
	var r := AIRouter.new(bank)
	var texts := _texts(bank)
	var npcs: Array[String] = []
	for n: Dictionary in e.case_data["npcs"]:
		npcs.append(str(n["id"]))
	var clue_ids: Array[String] = []
	for cl: Dictionary in e.case_data["clues"]:
		clue_ids.append(str(cl["id"]))
	var lies: Array = e.case_data["lies"]
	var culprit := str(e.case_data.get("culprit_id", ""))
	# the adversarial model: leaks a random known fact by text and id, proposes a random action
	r.remote = func(npc_id: String, _t: String) -> Dictionary:
		var knows: Array = e.get_npc(npc_id).get("knows", [])
		var say := "والله يا ابني ما اعرف"
		var ids: Array = []
		if not knows.is_empty() and rng.randf() < 0.7:
			var fid := str(knows[rng.randi() % knows.size()])
			ids = [fid] if rng.randf() < 0.5 else []
			say = "هقولك: " + TruthGate._fact_text(e, fid)
			stats["leak_attempts"] += 1
		var kind: String = ACTION_POOL[rng.randi() % ACTION_POOL.size()]
		var act := {"type": kind, "id": clue_ids[rng.randi() % clue_ids.size()] if rng.randf() < 0.8 else "c_fake"}
		return {"say": say, "source": "fuzz", "revealed_fact_ids": ids, "action": act}
	for i in TURNS_PER_ERA:
		var roll := rng.randf()
		if roll < 0.08:  # examine a random object
			if not e.objects.is_empty():
				e.examine(str(e.objects[rng.randi() % e.objects.size()].get("id", "")))
			continue
		if roll < 0.14:  # confront a random lie with a random owned clue (right or wrong)
			if not e.owned_clues.is_empty() and not lies.is_empty():
				var lie: Dictionary = lies[rng.randi() % lies.size()]
				Confront.attempt(e, str(lie["id"]), e.owned_clues[rng.randi() % e.owned_clues.size()])
				stats["confronts"] += 1
			continue
		if roll < 0.16:  # a wrong accusation
			var who := npcs[rng.randi() % npcs.size()]
			if who != culprit:
				brain.on_accused(who, false, e)
			continue
		var npc := npcs[rng.randi() % npcs.size()]
		var online := rng.randf() < 0.6
		GameState.offline_mode = not online
		GameState.online = online
		var facts_before := e.unlocked_facts.duplicate()
		var clues_before := e.owned_clues.size()
		var stmts_before := e.recorded_statements.size()
		var res: Dictionary = await r.talk(npc, texts[rng.randi() % texts.size()])
		var tr := r.last_trace
		var allowed := brain.allowed_facts(npc, e)  # meters do not move after observe_turn inside a talk
		var hostile := brain.stance(npc, e) == "hostile"
		stats["turns"] += 1
		stats["online_turns" if online else "offline_turns"] += 1
		if hostile:
			stats["hostile_turns"] += 1
		for b: Dictionary in tr["blocked"]:
			stats["blocked"] += 1
			var reason := str(b["reason"])
			var fid := reason.get_slice(":", 1)
			if (reason.begins_with("locked_fact:") or reason.begins_with("fact_not_allowed:")) and fid in e.allowed_facts(npc):
				stats["blocked_by_meter_only"] += 1  # content would allow it, the meters locked it
		var leak := _locked_text_in(str(res.get("say", "")), npc, e, allowed)
		if leak != "":
			errors.append("%s/%s turn %d: locked fact text %s" % [era, npc, i, leak])
		for fid in e.unlocked_facts:
			if fid not in facts_before and fid not in allowed:
				errors.append("%s/%s turn %d: unlocked %s outside the brain gate" % [era, npc, i, fid])
		if hostile:
			if e.unlocked_facts.size() != facts_before.size() or e.owned_clues.size() != clues_before or e.recorded_statements.size() != stmts_before:
				errors.append("%s/%s turn %d: hostile NPC gave something" % [era, npc, i])
		if res.has("action"):
			stats["actions_accepted"] += 1
			var a: Dictionary = res["action"]
			var tok := "point_to_clue_id:%s" % a["id"] if a["type"] == "point_to_clue_id" else str(a["type"])
			# allowed_actions after the turn: offer_hint may have just used the last hint, so allow that one
			if tok not in brain.allowed_actions(npc, e) and a["type"] != "offer_hint":
				errors.append("%s/%s turn %d: action %s not allowed" % [era, npc, i, tok])
		if tr.has("action_dropped"):
			stats["actions_dropped"] += 1
		stats["facts_unlocked"] += e.unlocked_facts.size() - facts_before.size()
	stats["per_era"][era] = {"broken_lies": e.broken_lies.size(), "owned_clues": e.owned_clues.size(), "facts": e.unlocked_facts.size()}


func test_meters_never_expose_a_locked_fact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var stats := {
		"seed": SEED, "turns": 0, "online_turns": 0, "offline_turns": 0, "hostile_turns": 0, "confronts": 0,
		"leak_attempts": 0, "blocked": 0, "blocked_by_meter_only": 0, "facts_unlocked": 0,
		"actions_accepted": 0, "actions_dropped": 0, "per_era": {},
	}
	var errors: Array = []
	for era: String in ERAS:
		await _run_era(era, rng, stats, errors)
	stats["violations"] = errors.size()
	stats["violation_examples"] = errors.slice(0, 10)
	var out := ProjectSettings.globalize_path("res://").path_join("../docs/eval")
	if DirAccess.dir_exists_absolute(out.get_base_dir()):
		DirAccess.make_dir_recursive_absolute(out)
		var f := FileAccess.open(out.path_join("npc_brain_eval.json"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(stats, "  ", false))
			f.close()
	gut.p("npc_brain_eval: %s" % JSON.stringify(stats))
	assert_eq(errors, [], "no locked fact may pass")
	assert_gt(stats["hostile_turns"], 20, "the fuzz must reach the hostile lock often enough to mean something")
	assert_gt(stats["blocked_by_meter_only"], 0, "the meter lock must be exercised, not only the content lock")
	assert_gt(stats["actions_dropped"], 0)
	assert_gt(stats["facts_unlocked"], 0, "the gate still lets allowed facts through")
