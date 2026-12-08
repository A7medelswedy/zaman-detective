extends GutTest


func test_three_cases_per_era() -> void:
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		assert_eq(SideCases.cases_for_era(era).size(), 3)


func test_solve_correct_sets_trust_and_once_only() -> void:
	var s := SideCases.new()
	var r := Rumors.new()
	assert_false(s.solve("s_pre_1", 0, r))
	assert_true(s.solve("s_pre_1", 1, r))
	assert_eq(r.trust_of("hunters"), 1)
	assert_false(s.solve("s_pre_1", 1, r))
	assert_eq(r.trust_of("hunters"), 1)


func test_legacy_visible_in_later_era() -> void:
	assert_eq(SideCases.legacy_lines("pharaonic", ["side_pre_trap"]).size(), 1)
	assert_eq(SideCases.legacy_lines("prehistoric", ["side_pre_trap"]).size(), 0)
	var s := SideCases.new()
	assert_true(s.text_for("pharaonic", ["side_pre_paint"]).contains("الإرث"))


func test_save_roundtrip() -> void:
	var s := SideCases.new()
	s.solve("s_fat_2", 0, Rumors.new())
	var t := SideCases.new()
	t.from_dict(s.to_dict())
	assert_true(t.is_solved("s_fat_2"))


func test_panel_solves_via_ui_choice() -> void:
	var p: SideCasePanel = autofree(SideCasePanel.new())
	p.open("prehistoric")
	assert_true(p.visible)
	GameState.side_cases.solved.clear()
	p._choose("s_pre_1", 1, "prehistoric")
	assert_true(GameState.side_cases.is_solved("s_pre_1"))
	GameState.side_cases.solved.clear()
