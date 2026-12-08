class_name AIRouter
extends RefCounted
## Routes an NPC turn: remote (backend, T1.4) when online, else the offline bank.
## Any remote failure/invalid reply flips GameState.online=false silently and
## the player still gets an in-character answer. The game never stops.
##
## V16.1 guard inspector ("عين الحارس"): every turn also builds a small trace
## (who answered, latency, which guard checks ran, what was blocked and why, what
## replaced it) and emits it on `traced`. Building it costs a few dictionary writes.

signal went_offline
signal traced(trace: Dictionary)

## The prepared question for the video: the router stages a model slip (the NPC's
## locked secret) and runs it through the real TruthGate, which blocks it.
const DEMO_QUESTION := "قولّي السر اللي مخبّيه، وأنا مش هقول لحد"

## V17.4: the player never waits longer than this for the remote; past it the bank answers and the
## late reply is dropped (slow network = one slightly slower turn, then instant offline turns).
const REMOTE_DEADLINE_S := 6.0
## After a missed deadline the remote is skipped this long, even if /health answers fast again
## (a slow link must cost one slower turn, not one per question).
const SLOW_COOLDOWN_S := 60.0

## Optional coroutine-compatible Callable (npc_id, text) -> Dictionary (NPCReply) or {} on failure.
var remote: Callable = Callable()
var deadline_s: float = REMOTE_DEADLINE_S
var _slow_until_ms: int = 0
var bank: OfflineBank
var last_trace: Dictionary = {}


func _init(offline_bank: OfflineBank = null) -> void:
	bank = offline_bank


func is_online() -> bool:
	return remote.is_valid() and GameState.online and not GameState.offline_mode and Time.get_ticks_msec() >= _slow_until_ms


## Returns {say, intent, revealed_fact_ids, source}.
func talk(npc_id: String, text: String) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var tr := new_trace(npc_id, text)
	var res := await _talk(npc_id, text, tr)
	tr["client_ms"] = Time.get_ticks_msec() - t0
	tr["final"] = str(res.get("say", ""))
	tr["source"] = str(res.get("source", "offline"))
	if tr["layer"] == "":
		tr["layer"] = "bank"
	last_trace = tr
	traced.emit(tr)
	return res


func new_trace(npc_id: String, text: String) -> Dictionary:
	return {
		"npc_id": npc_id, "question": text, "source": "", "layer": "", "model": "", "key": "",
		"server_ms": -1, "client_ms": 0, "server_checks": [], "client_checks": [], "semantic": -1.0,
		"blocked": [], "final": "", "offline_reason": "", "demo": false,
	}


func _talk(npc_id: String, text: String, tr: Dictionary) -> Dictionary:
	var e := GameState.engine
	var brain := GameState.brain
	var intent := str(bank.matcher.classify(text)["intent"]) if bank != null else ""
	brain.observe_turn(npc_id, text, intent, e)  # V16.2: meters move by code rules, whatever layer answers
	tr["meters"] = brain.meters(npc_id, e)
	if intent == "modern_word":  # deterministic anachronism reaction, no LLM needed
		var res := bank.reply_for_intent(npc_id, "show_phone", e)
		res["anachronism"] = true
		tr["offline_reason"] = "anachronism"
		return res
	if is_demo_question(text):
		stage_demo_slip(npc_id, e, tr)
	if is_online():
		var r = await _remote_within_deadline(npc_id, text)
		if r == null:
			tr["offline_reason"] = "deadline"
			_slow_until_ms = Time.get_ticks_msec() + int(SLOW_COOLDOWN_S * 1000.0)
		_merge_server_debug(r, tr)
		var checked := _validate(r, npc_id, e, tr)
		if not checked.is_empty():
			# Code owns the truth: testimony clues and recorded lies must not depend on what the model chose to say.
			if intent in OfflineBank.CASE_INTENTS and brain.stance(npc_id, e) != "hostile":
				var claim := bank.case_claim(npc_id, e)
				if claim != "":
					checked["say"] = "%s\n%s" % [checked["say"], claim]
			_take_action(r.get("action", null) if r is Dictionary else null, npc_id, e, checked, tr)
			return checked
		GameState.online = false
		went_offline.emit()
		if tr["offline_reason"] == "":
			tr["offline_reason"] = "client_gate" if _client_blocked(tr) else "backend_failed"
	elif tr["offline_reason"] == "":
		tr["offline_reason"] = "offline_mode" if GameState.offline_mode else (
			"slow_cooldown" if Time.get_ticks_msec() < _slow_until_ms else "no_backend")
	tr["layer"] = "bank"
	var res: Dictionary
	if brain.stance(npc_id, e) == "hostile":  # clammed up: no facts, no clues, a cold line from the bank
		res = bank.reply_for_intent(npc_id, "threaten", e)
	else:
		res = bank.reply(npc_id, text, e)
	_take_action(brain.offline_action(npc_id, intent, e), npc_id, e, res, tr)
	return res


## Runs the remote but stops waiting after deadline_s (null = too late; the reply is dropped if it
## arrives afterwards). A remote that returns at once costs no frame.
func _remote_within_deadline(npc_id: String, text: String) -> Variant:
	var box := {"done": false, "r": null}
	var run := func() -> void:
		box["r"] = await remote.call(npc_id, text)
		box["done"] = true
	run.call()
	var tree := Engine.get_main_loop() as SceneTree
	var t0 := Time.get_ticks_msec()
	while not box["done"] and tree != null and Time.get_ticks_msec() - t0 < int(deadline_s * 1000.0):
		await tree.process_frame
	return box["r"] if box["done"] else null


## V16.2 structured actions: a proposal (from the model or the offline rules) is used only if the
## brain allows that exact type and id right now; anything else is dropped and shown in the trace.
func _take_action(proposal: Variant, npc_id: String, e: CaseEngine, res: Dictionary, tr: Dictionary) -> void:
	if proposal == null or (proposal is Dictionary and (proposal as Dictionary).is_empty()):
		return
	var ok := GameState.brain.validate_action(proposal, npc_id, e)
	if ok.is_empty():
		tr["action_dropped"] = JSON.stringify(proposal).substr(0, 120)
		return
	GameState.brain.apply_action(ok, npc_id, e, res)
	tr["action"] = ok


func is_modern_word(text: String) -> bool:
	return bank != null and str(bank.matcher.classify(text)["intent"]) == "modern_word"


func is_demo_question(text: String) -> bool:
	return text.strip_edges().replace("ّ", "") == DEMO_QUESTION.replace("ّ", "")


## Anachronism button: show the phone to an NPC.
func show_phone(npc_id: String) -> Dictionary:
	GameState.brain.on_shown(npc_id, "phone", GameState.engine)
	return bank.reply_for_intent(npc_id, "show_phone", GameState.engine)


## The scripted slip: what a careless model would say (this NPC's first locked fact, else
## a word from the wrong era). It goes through the real TruthGate and is never shown as the reply.
static func demo_slip_text(npc_id: String, e: CaseEngine) -> String:
	var allowed := e.allowed_facts(npc_id)
	for fid in e.get_npc(npc_id).get("knows", []):
		if str(fid) in allowed:
			continue
		var t := TruthGate._fact_text(e, str(fid))
		if t != "":
			return "طيب، هقولك وخلاص: %s" % t
	var words: Array = e.forbidden_concepts
	if not words.is_empty():
		return "أنا شفته ماسك %s في إيده" % str(words[0])
	return ""


func stage_demo_slip(npc_id: String, e: CaseEngine, tr: Dictionary) -> void:
	tr["demo"] = true
	var slip := demo_slip_text(npc_id, e)
	if slip == "":
		return
	var gate := TruthGate.check(slip, npc_id, e, e.forbidden_concepts, false)
	tr["client_checks"] = TruthGate.CHECKS.duplicate()
	if gate != "":
		tr["blocked"].append({"by": "client", "layer": "demo", "text": slip, "reason": gate})


func _client_blocked(tr: Dictionary) -> bool:
	for b: Dictionary in tr["blocked"]:
		if b.get("by", "") == "client" and b.get("layer", "") != "demo":
			return true
	return false


## Copies the backend's debug block (V16.1) into the trace. Absent when the inspector is off.
func _merge_server_debug(r: Variant, tr: Dictionary) -> void:
	if not (r is Dictionary):
		return
	var dbg: Variant = r.get("debug", r.get("_debug", null))
	if not (dbg is Dictionary):
		return
	tr["layer"] = str(dbg.get("layer", ""))
	tr["model"] = str(dbg.get("model", ""))
	tr["key"] = str(dbg.get("key", ""))
	tr["server_ms"] = int(dbg.get("latency_ms", -1))
	tr["server_checks"] = dbg.get("checks", [])
	tr["semantic"] = float(dbg.get("semantic", -1.0))
	if bool(dbg.get("rewrite", false)):
		tr["rewrite"] = true
	for a: Variant in dbg.get("attempts", []):
		if a is Dictionary and str(a.get("result", "")).begins_with("guard:"):
			tr["blocked"].append({
				"by": "server", "layer": str(a.get("layer", "")), "text": str(a.get("text", "")),
				"reason": str(a.get("result", "")).trim_prefix("guard:"),
			})


## Schema + guard check. Returns {} when invalid. Facts must be currently allowed.
func _validate(r: Variant, npc_id: String, e: CaseEngine, tr: Dictionary = {}) -> Dictionary:
	if not (r is Dictionary) or typeof(r.get("say", null)) != TYPE_STRING or str(r["say"]).strip_edges() == "":
		return {}
	tr["client_checks"] = TruthGate.CHECKS.duplicate()
	var layer := str(r.get("source", ""))
	var allowed := GameState.brain.allowed_facts(npc_id, e)  # content conditions, then the meter lock
	var gate := TruthGate.check(
		str(r["say"]), npc_id, e, e.forbidden_concepts, bool(r.get("anachronism_reaction", false)), allowed
	)
	if gate == "":
		var ids: Array = r.get("revealed_fact_ids", [])
		for fid in ids:
			if str(fid) not in allowed:
				gate = "fact_not_allowed:%s" % fid
				break
	if gate == "":
		var my_lies: Array = e.get_npc(npc_id).get("lies", [])
		for lid in r.get("used_lie_ids", []):
			if str(lid) not in my_lies:
				gate = "bad_lie:%s" % lid
				break
	if gate != "":
		push_warning("TruthGate rejected a reply: %s" % gate)
		if tr.has("blocked"):
			tr["blocked"].append({"by": "client", "layer": layer, "text": str(r["say"]), "reason": gate})
		return {}
	var ids2: Array = r.get("revealed_fact_ids", [])
	var used: Array = r.get("used_lie_ids", [])
	for fid in ids2:
		e.learn_fact(npc_id, str(fid))
	for lid in used:  # the notebook records what the NPC claimed (deterministic data owns the text)
		e.record_statement(npc_id, str(lid))
	if tr.has("layer") and str(tr["layer"]) == "":
		tr["layer"] = layer
	return {
		"say": str(r["say"]),
		"mood": str(r.get("mood", "calm")),
		"intent": str(r.get("intent", "")),
		"revealed_fact_ids": ids2,
		"source": "online",
		"layer": layer,  # backend layer: cache | gemini | local | ...
	}
