extends GutTest


func _engine() -> CaseEngine:
	var eng := CaseEngine.new()
	eng.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	return eng


func test_tutorial_steps_in_order_and_skip() -> void:
	var t := Tutorial.new()
	assert_false(t.notify("accuse"), "out-of-order event ignored")
	assert_true(t.notify("moved"))
	assert_eq(t.current()["event"], "talked")
	t.skip_step()
	assert_eq(t.current()["event"], "asked")
	t.skip_all()
	assert_true(t.current().is_empty())
	assert_false(t.notify("notebook"))


func test_tutorial_finishes() -> void:
	var t := Tutorial.new()
	watch_signals(t)
	for s: Dictionary in Tutorial.STEPS:
		t.notify(str(s["event"]))
	assert_signal_emitted(t, "finished")
	assert_false(t.active)


func test_prefs_roundtrip() -> void:
	var path := "user://test_prefs.json"
	var p := Prefs.new()
	assert_true(p.set_difficulty("hard"))
	assert_false(p.set_difficulty("nope"))
	p.set_text_scale(9.0)
	assert_eq(p.text_scale, 1.5)
	p.save(path)
	var q := Prefs.new()
	q.load_from(path)
	assert_eq(q.difficulty, "hard")
	assert_eq(q.text_scale, 1.5)


func test_hint_progression_never_names_culprit() -> void:
	var eng := _engine()
	assert_true(Hints.next_hint(eng).contains("ابدأ"))
	var cid := str(eng.case_data["clues"][0]["id"])
	eng.owned_clues.append(cid)
	assert_ne(Hints.next_hint(eng), "")
	eng.solved = true
	assert_true(Hints.next_hint(eng).contains("اتحلت"))
	assert_true(Hints.summary(eng).contains("الأدلة"))


func test_hint_costs_time_by_difficulty() -> void:
	var gs := GameState
	gs.load_era("prehistoric")
	var before := gs.clock.minutes
	gs.prefs.set_difficulty("story")
	gs.use_hint()
	assert_eq(gs.clock.minutes, before, "story hints are free")
	gs.prefs.set_difficulty("detective")
	gs.use_hint()
	assert_eq(gs.clock.minutes, before + 15)
	gs.prefs.set_difficulty("hard")
	var b2 := gs.clock.minutes
	gs.spend_time("talk")
	assert_eq(gs.clock.minutes, b2 + 15, "hard clock is 1.5x (talk 10)")
	gs.prefs.set_difficulty("detective")
