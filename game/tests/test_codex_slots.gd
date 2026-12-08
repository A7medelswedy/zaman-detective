extends GutTest


func test_codex_unlock_once() -> void:
	var c := Codex.new()
	assert_true(c.unlock("nile"))
	assert_false(c.unlock("nile"))
	assert_false(c.unlock("nope"))
	assert_eq(c.visible_entries().size(), 1)


func test_codex_era_and_roundtrip() -> void:
	var c := Codex.new()
	assert_eq(c.unlock_era("fatimid"), 2)
	var d := Codex.new()
	d.from_dict(c.to_dict())
	assert_eq(d.unlocked.size(), 2)


func test_slot_paths() -> void:
	assert_eq(GameState.slot_path(1), GameState.SAVE_PATH)
	assert_ne(GameState.slot_path(2), GameState.slot_path(3))
	assert_true(GameState.slot_summary(3).begins_with("خانة 3"))
