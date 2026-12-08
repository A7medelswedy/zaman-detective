extends GutTest


func test_title_buttons_and_controls_overlay() -> void:
	var t := TitleScreen.new()
	add_child_autofree(t)
	watch_signals(t)
	assert_false(t.overlay.visible)
	t.show_controls()
	assert_true(t.overlay.visible)
	assert_eq(t.continue_btn.disabled, not TitleScreen.has_save())


func test_notebook_shows_quests_and_summary() -> void:
	var eng := CaseEngine.new()
	eng.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	var nb := Notebook.new()
	add_child_autofree(nb)
	nb.refresh(eng)
	assert_gt(nb.quest_scroll.get_child(0).get_child_count(), 0)  # quests live on the scroll now
	assert_true(nb.text.text.contains("ملخّص"))


func test_credits_screen_names_cc_by_author() -> void:
	var t := TitleScreen.new()
	add_child_autofree(t)
	assert_false(t.credits_overlay.visible)
	var text := "\n".join(TitleScreen.CREDITS)
	assert_string_contains(text, "Oneironauticus")
	assert_string_contains(text, "CC BY 4.0")
