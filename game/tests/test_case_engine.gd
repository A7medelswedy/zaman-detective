extends GutTest

var engine: CaseEngine
var era: Dictionary


func before_each() -> void:
	era = CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	engine = CaseEngine.new()
	engine.load_era(era)


func test_era_loaded() -> void:
	assert_false(era.is_empty())
	assert_eq(engine.era_id, "pharaonic")


func test_gated_fact_hidden_until_lie_broken() -> void:
	assert_does_not_have(engine.allowed_facts("senenmut"), "f_scribe_absent")
	engine.examine("o_dice")
	assert_true(Confront.attempt(engine, "l_senenmut_never_left", "c_dice"))
	assert_has(engine.allowed_facts("senenmut"), "f_scribe_absent")


func test_confront_without_clue_fails_and_raises_suspicion() -> void:
	assert_false(Confront.attempt(engine, "l_senenmut_never_left", "c_dice"))
	assert_eq(engine.suspicion, 1)


func test_confront_wrong_clue_fails() -> void:
	engine.examine("o_lamps")
	assert_false(Confront.attempt(engine, "l_senenmut_never_left", "c_lamp_oil"))
	assert_does_not_have(engine.broken_lies, "l_senenmut_never_left")


func test_gated_clue_needs_requirement() -> void:
	assert_eq(engine.ask_for_clue("bata", "c_bata_testimony"), "")
	assert_eq(engine.examine("o_seal"), "")
	engine.examine("o_dice")
	Confront.attempt(engine, "l_senenmut_never_left", "c_dice")
	assert_eq(engine.ask_for_clue("bata", "c_bata_testimony"), "c_bata_testimony")


func test_wrong_accusation() -> void:
	var r := Accuse.attempt(engine, "senenmut", "سداد دين أخوها")
	assert_false(r["correct"])
	assert_false(engine.solved)
	r = Accuse.attempt(engine, "neferet", "الطمع في الذهب")
	assert_true(r["culprit_ok"])
	assert_false(r["motive_ok"])


func test_replay_solution_path_solves_case() -> void:
	var accused := false
	for step in era["case"]["solution_path"]:
		match step["op"]:
			"examine":
				assert_eq(engine.examine(step["target"]), step["clue"], "examine %s" % step["target"])
			"earn_trust":  # V19: polite talk raises trust (NpcBrain); the replay sets the level it reaches
				engine.trust[str(step["npc"])] = maxi(int(engine.trust.get(str(step["npc"]), 0)), int(step["to"]))
			"ask":
				assert_eq(engine.ask_for_clue(step["npc"], step["clue"]), step["clue"])
			"confront":
				assert_true(
					Confront.attempt(engine, step["lie"], step["clue"]), "confront %s" % step["lie"]
				)
			"learn":
				assert_true(engine.learn_fact(step["npc"], step["fact"]), "learn %s" % step["fact"])
			"accuse":
				var r := Accuse.attempt(engine, step["culprit_id"], step["motive_id"])
				assert_true(r["correct"])
				accused = true
	assert_true(accused)
	assert_true(engine.solved)
	assert_eq(engine.suspicion, 0)
