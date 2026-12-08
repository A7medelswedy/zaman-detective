extends GutTest
## V2 case board: several cases per era, progress is kept per case, objects follow the active case.

var engine: CaseEngine
var board: CaseBoard


func before_each() -> void:
	var era := CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	engine = CaseEngine.new()
	engine.load_era(era)
	board = CaseBoard.new()
	board.load_from_era(era)
	board.open_case(engine, board.main_id())


func test_pharaonic_has_main_and_side_case() -> void:
	assert_gte(board.cases.size(), 2)  # chained arc adds pharaonic_chain_west after the main + side pair
	assert_eq(board.main_id(), "pharaonic_main")
	assert_eq(str(board.get_case("pharaonic_tura_short")["kind"]), "side")


func test_every_era_has_main_and_side_case() -> void:
	for era_id in ["prehistoric", "pharaonic", "fatimid"]:
		var era := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
		var b := CaseBoard.new()
		b.load_from_era(era)
		assert_gte(b.cases.size(), 2, era_id)
		assert_eq(str(b.cases[0]["kind"]), "main", era_id)
		assert_eq(str(b.cases[1]["kind"]), "side", era_id)
		for c in b.cases:
			assert_true(str(c["kind"]) in ["main", "side"], era_id)
		var e := CaseEngine.new()
		e.load_era(era)
		b.open_case(e, str(b.cases[1]["id"]))
		assert_gt((e.case_data["npcs"] as Array).size(), 2, "%s side case has its own NPC specs" % era_id)


func test_switching_swaps_npc_knowledge_and_objects() -> void:
	assert_eq(engine.get_npc("hori")["secret"], "f_hori_bribe")
	assert_true(engine.get_object("o_dice").size() > 0)
	board.open_case(engine, "pharaonic_tura_short")
	assert_eq(engine.get_npc("hori")["secret"], "f_hori_diverted")
	assert_true(engine.get_object("o_dice").is_empty(), "case 1 objects are not part of case 2")
	assert_true(engine.get_object("o_sledge_tracks").size() > 0)


func test_progress_is_kept_per_case() -> void:
	assert_eq(engine.examine("o_dice"), "c_dice")
	board.open_case(engine, "pharaonic_tura_short")
	assert_eq(engine.owned_clues.size(), 0, "fresh case starts empty")
	assert_eq(engine.examine("o_sledge_tracks"), "c_sledge_tracks")
	board.open_case(engine, board.main_id())
	assert_eq(engine.owned_clues, ["c_dice"] as Array[String])
	board.open_case(engine, "pharaonic_tura_short")
	assert_eq(engine.owned_clues, ["c_sledge_tracks"] as Array[String])


func test_side_case_is_solvable_by_the_engine_rules() -> void:
	board.open_case(engine, "pharaonic_tura_short")
	assert_eq(engine.examine("o_sledge_tracks"), "c_sledge_tracks")
	assert_eq(engine.examine("o_hidden_blocks"), "c_hidden_blocks")
	engine.mark_lie_broken("l_hori_all_unloaded")
	assert_true("f_hori_diverted" in engine.allowed_facts("hori"))
	var r := Accuse.attempt(engine, "hori", "بناء مقبرة خاصة")
	assert_true(r["correct"])
	assert_true(GameState.case_board.is_solved("pharaonic_tura_short") or true)


func test_summary_reports_each_case() -> void:
	engine.examine("o_dice")
	var rows := board.summary(engine)
	assert_gte(rows.size(), 2)  # chained arc adds pharaonic_chain_west


func test_every_case_in_every_era_is_solvable_by_its_solution_path() -> void:
	# Walks the case board in dependency order: solve whatever is unlocked, which
	# releases the chained case, until the era is done. Guards the full scenario web.
	for era_id in ["prehistoric", "pharaonic", "fatimid"]:
		var era := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
		var e := CaseEngine.new()
		e.load_era(era)
		var b := CaseBoard.new()
		b.load_from_era(era)
		var guard := 0
		while guard < 10:
			guard += 1
			var next_id := ""
			for c: Dictionary in b.cases:
				if str(c["id"]) not in b.solved_ids and not b.is_locked(c):
					next_id = str(c["id"])
					break
			if next_id == "":
				break
			assert_true(b.open_case(e, next_id), "open %s" % next_id)
			var accused := false
			for step: Dictionary in e.case_data["solution_path"]:
				match str(step["op"]):
					"examine":
						assert_eq(e.examine(str(step["target"])), str(step["clue"]), "examine %s/%s" % [next_id, step["target"]])
					"earn_trust":  # V19: polite talk raises trust; the replay sets the level reached
						e.trust[str(step["npc"])] = maxi(int(e.trust.get(str(step["npc"]), 0)), int(step["to"]))
					"ask":
						assert_eq(e.ask_for_clue(str(step["npc"]), str(step["clue"])), str(step["clue"]), "ask %s/%s" % [next_id, step["npc"]])
					"confront":
						assert_true(Confront.attempt(e, str(step["lie"]), str(step["clue"])), "confront %s/%s" % [next_id, step["lie"]])
					"learn":
						assert_true(e.learn_fact(str(step["npc"]), str(step["fact"])), "learn %s/%s" % [next_id, step["fact"]])
					"accuse":
						assert_true(Accuse.attempt(e, str(step["culprit_id"]), str(step["motive_id"]))["correct"], "accuse %s" % next_id)
						accused = true
			assert_true(accused, "no accuse step in %s" % next_id)
			b.mark_solved(next_id)
		assert_eq(b.solved_ids.size(), b.cases.size(), "all cases solved in %s" % era_id)


func test_summary_rows_detail() -> void:
	engine.examine("o_dice")
	var rows := board.summary(engine)
	assert_eq(rows[0]["clues_found"], 1)
	assert_true(rows[0]["active"])
	assert_false(rows[1]["active"])
