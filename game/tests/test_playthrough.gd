extends GutTest
## V6.1: headless end-to-end QA. Every era is solved from its data (solution path),
## taken through the court (conviction route AND loophole route), the end card renders,
## the fragment is awarded; after all three the finale is ready. Also checks the era
## scenes instantiate within a time budget.

const ERAS := ["prehistoric", "pharaonic", "fatimid"]


func _replay(engine: CaseEngine) -> void:
	for step: Dictionary in engine.case_data["solution_path"]:
		match step["op"]:
			"examine":
				assert_eq(engine.examine(step["target"]), step["clue"], "examine " + str(step["target"]))
			"earn_trust":  # V19: polite talk raises trust; the replay sets the level reached
				engine.trust[str(step["npc"])] = maxi(int(engine.trust.get(str(step["npc"]), 0)), int(step["to"]))
			"ask":
				assert_eq(engine.ask_for_clue(step["npc"], step["clue"]), step["clue"])
			"confront":
				assert_true(Confront.attempt(engine, step["lie"], step["clue"]), "confront " + str(step["lie"]))
			"learn":
				assert_true(engine.learn_fact(step["npc"], step["fact"]))
			"accuse":
				assert_true(Accuse.attempt(engine, step["culprit_id"], step["motive_id"])["correct"])


## Conventional route: swear every sworn-witness, present every clue, break statements.
func _convict(engine: CaseEngine) -> Dictionary:
	var court := CourtEngine.from_case(engine.case_data, engine.owned_clues)
	assert_true(court.has_trial())
	assert_true(court.open_session()["ok"])
	for rule: Dictionary in court.trial.get("evidence_rules", []):
		var who := str(rule.get("needs_oath", ""))
		if who != "":
			assert_true(court.swear(who)["ok"])
	for c in engine.owned_clues:
		assert_true(court.present(c)["ok"])
	for st: Dictionary in court.statements():
		for c in st.get("contradicted_by", []):
			if str(c) in engine.owned_clues:
				assert_true(court.contradict(str(st["id"]), str(c))["broken"])
				break
	return court.verdict()


func _loophole(engine: CaseEngine) -> Dictionary:
	var court := CourtEngine.from_case(engine.case_data, engine.owned_clues)
	court.open_session()
	court.present(str(engine.owned_clues[0]))
	for l: Dictionary in court.trial.get("loopholes", []):
		if court.argue_loophole(str(l["id"]))["valid"]:
			break
	return court.verdict()


func test_all_eras_full_playthrough() -> void:
	var tl := GameState.timeline_manager
	var fragments_before := GameState.fragments.duplicate()
	for era in ERAS:
		assert_true(GameState.load_era(era), era)
		var e := GameState.engine
		_replay(e)
		assert_true(e.solved, era + " solved")
		var v := _convict(e)
		assert_eq(v["outcome"], "convicted", era + " conviction route: " + str(v))
		# fresh engine for the alternative route; clues are kept
		var v2 := _loophole(e)
		# a loophole needs clues the solver may not own; accept dismissed OR insufficient, never a crash
		assert_true(v2["outcome"] in ["dismissed", "insufficient"], era + " loophole " + str(v2))
		GameState.award_fragment(era)
		assert_true(era in GameState.fragments)
		var card := EndCard.new()
		add_child_autofree(card)
		var note := str(CaseEngine.load_era_file("res://data/eras/%s.json" % era).get("history_note", ""))
		assert_gt(note.length(), 20, era + " has a history note")
		var src := str(CaseEngine.load_era_file("res://data/eras/%s.json" % era).get("history_source_ar", ""))
		assert_gt(src.length(), 10, era + " history note has a source (V16.6)")
		card.show_for(e, note, true, src)
		assert_true(card.visible)
		assert_true(card.label.text.contains(note.strip_edges()))
		assert_true(card.label.text.contains("المصدر: " + src.strip_edges()), era + " end card shows the source")
		assert_true(tl != null)
	assert_true(GameState.finale_ready(), "3 fragments + 3 traces")
	GameState.fragments = fragments_before


func test_end_card_source_line_labels_case_background() -> void:
	var rh := {"real_history": {"source_ar": "بردية"}}
	assert_eq(EndCard.source_line(rh, "مصدر العصر"), "\nخلفية تاريخية: بردية")
	assert_eq(EndCard.source_line({}, "مصدر العصر"), "\nالمصدر: مصدر العصر")
	assert_eq(EndCard.source_line({}, ""), "")


func test_every_loophole_is_winnable_with_its_clues() -> void:
	for era in ERAS:
		GameState.load_era(era)
		var e := GameState.engine
		for l: Dictionary in e.case_data["trial"]["loopholes"]:
			var court := CourtEngine.from_case(e.case_data, l.get("requires_clues", []))
			court.open_session()
			for c in l.get("requires_clues", []):
				court.present(str(c))
			var r := court.argue_loophole(str(l["id"]))
			assert_true(r["ok"] and r["valid"], "%s/%s" % [era, l["id"]])
			assert_eq(court.verdict()["outcome"], "dismissed")


func test_wrong_accusation_never_solves() -> void:
	for era in ERAS:
		GameState.load_era(era)
		var e := GameState.engine
		var r := Accuse.attempt(e, "nobody", "nothing")
		assert_false(r["correct"])
		assert_false(e.solved)


func test_era_scenes_instantiate_within_budget() -> void:
	for era in ERAS:
		var path := "res://scenes/eras/%s.tscn" % era
		var t0 := Time.get_ticks_msec()
		var scene := load(path) as PackedScene
		assert_not_null(scene, path)
		var node := scene.instantiate()
		add_child_autofree(node)
		await get_tree().process_frame
		var dt := Time.get_ticks_msec() - t0
		assert_lt(dt, 4000, "%s took %d ms" % [era, dt])
		gut.p("%s scene ready in %d ms" % [era, dt])
