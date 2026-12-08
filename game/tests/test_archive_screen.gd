extends GutTest


func test_archive_lists_unlocked_codex_and_slots() -> void:
	var cx := Codex.new()
	var a := ArchiveScreen.new(cx, true)
	add_child_autofree(a)
	assert_eq(a.codex_list.get_child_count(), 1)  # placeholder only
	cx.unlock("nile")
	a.refresh()
	assert_eq(a.codex_list.get_child_count(), 1)
	assert_true((a.codex_list.get_child(0) as Label).text.contains("النيل"))
	assert_eq(a.slot_rows.get_child_count(), GameState.MAX_SLOTS)


func test_slot_buttons_emit() -> void:
	var a := ArchiveScreen.new(Codex.new(), true)
	add_child_autofree(a)
	watch_signals(a)
	var row := a.slot_rows.get_child(1) as HBoxContainer
	(row.get_child(2) as Button).pressed.emit()
	assert_signal_emitted_with_parameters(a, "slot_save", [2])
