extends GutTest
## V16.2 NPC brain ("LLM proposes, code disposes"): memory, trust/fear meters, actions, stuck hints.
## Every rule here is deterministic code; the model never moves a meter or unlocks a fact.

const THREAT := "انطق والا هضربك"
const CRIME_Q := "مين سرق البردية"

var _saved_online: bool
var _saved_offline: bool


func before_each() -> void:
	_saved_online = GameState.online
	_saved_offline = GameState.offline_mode
	GameState.brain = NpcBrain.new()
	GameState.load_era("pharaonic")
	GameState.online = false
	GameState.offline_mode = true


func after_each() -> void:
	GameState.online = _saved_online
	GameState.offline_mode = _saved_offline
	GameState.brain = NpcBrain.new()


func _e() -> CaseEngine:
	return GameState.engine


func _b() -> NpcBrain:
	return GameState.brain


func _router() -> AIRouter:
	return AIRouter.new(OfflineBank.load_for_era("pharaonic"))


func _fact_text(fid: String) -> String:
	return TruthGate._fact_text(_e(), fid)


# ---------------------------------------------------------------- (b) meters

func test_meters_start_neutral() -> void:
	assert_eq(_b().meters("senenmut", _e()), {"trust": 0, "fear": 0, "stance": "neutral"})


func test_rules_are_deterministic() -> void:
	var turns := [["ازيك يا عم", "greet"], [THREAT, "threaten"], ["لو سمحت قولي", "smalltalk"], ["انت غبي", "smalltalk"]]
	var a := NpcBrain.new()
	var b := NpcBrain.new()
	var e1 := CaseEngine.new()
	var e2 := CaseEngine.new()
	e1.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	e2.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	for t in turns:
		a.observe_turn("hori", t[0], t[1], e1)
		b.observe_turn("hori", t[0], t[1], e2)
	assert_eq(a.meters("hori", e1), b.meters("hori", e2))
	assert_eq(a.to_dict(), b.to_dict())


func test_threats_make_npc_hostile_and_afraid() -> void:
	_b().observe_turn("senenmut", THREAT, "threaten", _e())
	assert_eq(_b().rel_trust("senenmut", _e()), -2)
	assert_eq(_b().fear_of("senenmut"), 2)
	_b().observe_turn("senenmut", THREAT, "threaten", _e())
	assert_eq(_b().stance("senenmut", _e()), "hostile")


func test_rude_word_counts_even_without_threat_intent() -> void:
	_b().observe_turn("bata", "انت غبي", "smalltalk", _e())
	assert_eq(_b().rel_trust("bata", _e()), -2)
	assert_eq(_b().fear_of("bata"), 1)
	assert_eq(int(_b().memory["bata"]["rude"]), 1)


func test_politeness_and_greeting_build_trust_but_cannot_be_farmed() -> void:
	_b().observe_turn("bata", "السلام عليكم", "greet", _e())
	_b().observe_turn("bata", "السلام عليكم", "greet", _e())  # same visit: no second bonus
	assert_eq(_b().rel_trust("bata", _e()), 1)
	_b().observe_turn("bata", "لو سمحت احكيلي", "smalltalk", _e())
	_b().observe_turn("bata", "لو سمحت تاني", "smalltalk", _e())  # polite bonus at most every 3 turns
	assert_eq(_b().rel_trust("bata", _e()), 2)
	assert_eq(_b().stance("bata", _e()), "warm")


func test_asking_the_same_thing_three_times_costs_trust() -> void:
	for i in 3:
		_b().observe_turn("hori", CRIME_Q, "ask_about_crime", _e())
	assert_eq(_b().rel_trust("hori", _e()), -1)


func test_hostile_cools_down_on_calm_turns() -> void:
	_b().observe_turn("hori", THREAT, "threaten", _e())
	_b().observe_turn("hori", THREAT, "threaten", _e())
	assert_eq(_b().stance("hori", _e()), "hostile")
	_b().observe_turn("hori", "اسمك ايه", "smalltalk", _e())
	_b().observe_turn("hori", "اسمك ايه", "smalltalk", _e())
	assert_ne(_b().stance("hori", _e()), "hostile", "nobody stays locked forever")


func test_meters_are_clamped() -> void:
	for i in 20:
		_b().observe_turn("hori", THREAT, "threaten", _e())
	assert_eq(_b().fear_of("hori"), NpcBrain.FEAR_MAX)
	assert_gte(_b().rel_trust("hori", _e()), NpcBrain.TRUST_MIN)


func test_confront_and_accuse_move_meters() -> void:
	_b().on_confront("senenmut", "l_senenmut_never_left", true, _e())
	assert_eq(_b().fear_of("senenmut"), 2)
	_b().on_confront("hori", "l_hori_at_quarry", false, _e())
	assert_eq(_b().rel_trust("hori", _e()), -1)
	_b().on_accused("bata", false, _e())
	assert_eq(_b().rel_trust("bata", _e()), -3)
	assert_eq(_b().stance("bata", _e()), "hostile")


func test_real_confront_feeds_the_brain() -> void:
	_e().owned_clues.append("c_dice")
	assert_true(Confront.attempt(_e(), "l_senenmut_never_left", "c_dice"))
	assert_eq(_b().fear_of("senenmut"), 2)
	assert_true(_b().memory_lines("senenmut", _e())[-1].begins_with("كشف كدبتك"))


# ---------------------------------------------------------------- the reveal gate

func test_hostile_npc_reveals_nothing() -> void:
	assert_true("f_papyrus_missing" in _b().allowed_facts("senenmut", _e()))
	_b().change_trust("senenmut", _e(), NpcBrain.HOSTILE_AT)
	assert_eq(_b().allowed_facts("senenmut", _e()), [] as Array[String])


func test_brain_never_adds_a_fact() -> void:
	_b().change_trust("senenmut", _e(), NpcBrain.TRUST_MAX)
	for fid in _b().allowed_facts("senenmut", _e()):
		assert_true(fid in _e().allowed_facts("senenmut"))
	assert_false("f_scribe_absent" in _b().allowed_facts("senenmut", _e()), "a lie-locked fact stays locked")


func test_offline_hostile_turn_gives_no_fact_no_clue_no_statement() -> void:
	var r := _router()
	await r.talk("senenmut", THREAT)
	await r.talk("senenmut", THREAT)
	var facts := _e().unlocked_facts.size()
	var stmts := _e().recorded_statements.size()
	var res: Dictionary = await r.talk("senenmut", CRIME_Q)
	assert_eq(_b().stance("senenmut", _e()), "hostile")
	assert_eq(res["revealed_fact_ids"], [])
	assert_eq(_e().unlocked_facts.size(), facts)
	assert_eq(_e().recorded_statements.size(), stmts)
	assert_eq(r.last_trace["meters"]["stance"], "hostile")


func test_online_hostile_model_leak_is_blocked_by_id_and_by_text() -> void:
	GameState.offline_mode = false
	GameState.online = true
	_b().change_trust("senenmut", _e(), NpcBrain.TRUST_MIN)  # a calm turn cools by 1, still hostile
	var r := _router()
	var leak := _fact_text("f_papyrus_missing")  # content-allowed, but the meters lock it this turn
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "بص يا سيدي: " + leak, "source": "gemini", "revealed_fact_ids": []}
	var res: Dictionary = await r.talk("senenmut", "اسمك ايه")
	assert_eq(res["source"], "offline", "text leak blocked by the TruthGate override")
	assert_eq(r.last_trace["blocked"][0]["reason"], "locked_fact:f_papyrus_missing")
	GameState.online = true
	_b().change_trust("senenmut", _e(), NpcBrain.TRUST_MIN)
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "مش هقول حاجة", "source": "gemini", "revealed_fact_ids": ["f_papyrus_missing"]}
	res = await r.talk("senenmut", "اسمك ايه")
	assert_eq(res["source"], "offline")
	assert_eq(r.last_trace["blocked"][0]["reason"], "fact_not_allowed:f_papyrus_missing")


func test_online_neutral_allowed_fact_passes() -> void:
	GameState.offline_mode = false
	GameState.online = true
	var r := _router()
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "اسمي سننموت", "source": "gemini", "revealed_fact_ids": ["f_papyrus_missing"]}
	var res: Dictionary = await r.talk("senenmut", "اسمك ايه")
	assert_eq(res["source"], "online")
	assert_true("f_papyrus_missing" in _e().unlocked_facts)


# ---------------------------------------------------------------- (c) actions

func test_actions_need_the_right_stance() -> void:
	var acts := _b().allowed_actions("senenmut", _e())
	assert_true("refuse" in acts)
	assert_true("show_nervous" in acts, "has an unbroken lie")
	assert_false("offer_hint" in acts, "neutral NPCs do not hint")
	assert_false("show_nervous" in _b().allowed_actions("bata", _e()), "bata has no lie")
	_b().change_trust("bata", _e(), NpcBrain.WARM_AT)
	acts = _b().allowed_actions("bata", _e())
	assert_true("offer_hint" in acts)
	assert_true("point_to_clue_id:c_dice" in acts)
	assert_false("point_to_clue_id:c_steward_seal" in acts, "a clue whose requirement is not met")
	assert_false("point_to_clue_id:c_bata_testimony" in acts, "only object clues can be pointed at")


func test_invalid_proposals_are_dropped() -> void:
	_b().change_trust("bata", _e(), NpcBrain.WARM_AT)
	for bad: Variant in [
		null, "offer_hint", {"type": "give_gold"}, {"type": "point_to_clue_id", "id": "c_nope"},
		{"type": "point_to_clue_id", "id": "c_original_deed"}, {"type": "show_nervous"},
		{"type": "point_to_clue_id", "id": "c_steward_seal"},
	]:
		assert_eq(_b().validate_action(bad, "bata", _e()), {}, "dropped: %s" % str(bad))
	assert_eq(_b().validate_action({"type": "point_to_clue_id", "id": "c_dice"}, "bata", _e()), {"type": "point_to_clue_id", "id": "c_dice"})
	_e().owned_clues.append("c_dice")
	assert_eq(_b().validate_action({"type": "point_to_clue_id", "id": "c_dice"}, "bata", _e()), {}, "already found")


func test_hints_per_npc_are_capped() -> void:
	_b().change_trust("bata", _e(), NpcBrain.WARM_AT)
	for i in NpcBrain.MAX_HINTS_PER_NPC:
		var res := {}
		_b().apply_action({"type": "offer_hint", "id": ""}, "bata", _e(), res)
		assert_true(str(res.get("hint", "")) != "")
	assert_false("offer_hint" in _b().allowed_actions("bata", _e()))


func test_router_drops_a_bad_model_action_and_applies_a_good_one() -> void:
	GameState.offline_mode = false
	GameState.online = true
	_b().change_trust("bata", _e(), NpcBrain.WARM_AT)
	var r := _router()
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "اهلا يا ابني", "source": "gemini", "action": {"type": "point_to_clue_id", "id": "c_debt_tablet"}}
	var res: Dictionary = await r.talk("bata", "اسمك ايه")
	assert_false(res.has("action"))
	assert_true(r.last_trace.has("action_dropped"))
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "اهلا يا ابني", "source": "gemini", "action": {"type": "point_to_clue_id", "id": "c_dice"}}
	res = await r.talk("bata", "اسمك ايه")
	assert_eq(res["action"], {"type": "point_to_clue_id", "id": "c_dice"})
	assert_string_contains(str(res["hint"]), "بيشاور")
	assert_false("c_dice" in _e().owned_clues, "pointing never grants the clue: the player still has to look")


func test_offline_uses_the_same_action_rules() -> void:
	_b().change_trust("hori", _e(), NpcBrain.HOSTILE_AT)
	assert_eq(_b().offline_action("hori", "ask_alibi", _e()), {"type": "refuse", "id": ""})
	_b().change_trust("bata", _e(), NpcBrain.WARM_AT)
	assert_eq(_b().offline_action("bata", "ask_about_crime", _e()), {"type": "offer_hint", "id": ""})
	_b().change_fear("khenti", NpcBrain.AFRAID_AT)
	assert_eq(_b().offline_action("khenti", "smalltalk", _e()), {"type": "show_nervous", "id": ""})


# ---------------------------------------------------------------- (a) memory

func test_memory_lines_remember_across_visits() -> void:
	_b().observe_turn("hori", CRIME_Q, "ask_about_crime", _e())
	_b().observe_turn("bata", "اسمك ايه", "smalltalk", _e())
	_b().observe_turn("hori", "كنت فين", "ask_alibi", _e())
	_b().on_shown("hori", "phone", _e())
	var lines := _b().memory_lines("hori", _e())
	assert_string_contains(lines[0], "زيارة رقم 2")
	assert_string_contains("\n".join(lines), "الجريمة")
	assert_lte(lines.size(), NpcBrain.MEMORY_LINES)
	var latin := RegEx.create_from_string("[A-Za-z]")
	for l in lines:
		assert_null(latin.search(l), "no Latin script in the prompt memory: %s" % l)


func test_memory_never_contains_locked_fact_text() -> void:
	for t in [[CRIME_Q, "ask_about_crime"], ["كنت فين", "ask_alibi"], ["انت اللي سرقت", "accuse_direct"]]:
		_b().observe_turn("neferet", t[0], t[1], _e())
	var joined := "\n".join(_b().memory_lines("neferet", _e()))
	for fid in _e().get_npc("neferet")["knows"]:
		assert_false(_fact_text(str(fid)) in joined)


func test_brain_survives_save_and_era_reload() -> void:
	_b().observe_turn("hori", THREAT, "threaten", _e())
	var d := _b().to_dict()
	var copy := NpcBrain.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(copy.fear_of("hori"), 2)
	GameState.load_era("pharaonic")  # engine trust resets to content, brain share is re-applied
	assert_eq(_b().rel_trust("hori", _e()), -2)


# ---------------------------------------------------------------- (d) adaptive hints

func test_stuck_nudge_waits_then_points_at_least_explored_lead() -> void:
	_b().last_progress_sec = 100.0
	assert_eq(_b().stuck_nudge(_e(), 100.0 + NpcBrain.STUCK_SEC - 1.0), "")
	var line := _b().stuck_nudge(_e(), 100.0 + NpcBrain.STUCK_SEC + 1.0)
	assert_ne(line, "")
	assert_eq(_b().stuck_nudge(_e(), 100.0 + NpcBrain.STUCK_SEC + 2.0), "", "rate limited")
	_b().note_progress(500.0)
	assert_eq(_b().stuck_nudge(_e(), 501.0), "", "progress resets the clock")


func test_lead_prefers_a_ready_confrontation() -> void:
	_e().owned_clues.append("c_dice")
	var lead := _b().least_explored_lead(_e())
	assert_eq(lead["kind"], "confront")
	assert_eq(lead["target"], "l_senenmut_never_left")


func test_lead_picks_an_untouched_npc() -> void:
	for npc: Dictionary in _e().case_data["npcs"]:
		if npc["id"] != "ptahmose":
			_b().observe_turn(str(npc["id"]), "اسمك ايه", "smalltalk", _e())
	var lead := _b().least_explored_lead(_e())
	assert_eq(lead["kind"], "talk")
	assert_eq(lead["target"], "ptahmose")


func test_leads_never_leak_the_solution() -> void:
	var culprit := str(_e().case_data["culprit_id"])
	for i in 6:
		var lead := _b().least_explored_lead(_e())
		var txt := str(lead.get("text", ""))
		for f: Dictionary in _e().case_data["facts"]:
			if str(f["id"]) not in _e().unlocked_facts:
				assert_false(str(f["text"]) in txt)
		assert_false(TruthGate._names_culprit_as_guilty(txt, _e(), ""), "lead never names %s as guilty" % culprit)
		_b().observe_turn(str(lead.get("target", "bata")), "اسمك ايه", "smalltalk", _e())


func test_progress_signal_resets_stuck_clock() -> void:
	_b().last_progress_sec = 0.0
	_e().examine("o_dice")
	assert_gt(_b().last_progress_sec, 0.0)
