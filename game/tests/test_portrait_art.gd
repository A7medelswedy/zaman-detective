extends GutTest


func test_missing_art_returns_null() -> void:
	assert_null(PortraitArt.texture_for("no_such_npc", "calm"))


func test_role_titles_cover_all_manifest_npcs() -> void:
	for id in ["khenti", "qadi_ibrahim", "kabo", "archivist", "forger", "player"]:
		assert_ne(PortraitArt.role_title(id), "", id)


func test_dialogue_falls_back_without_art() -> void:
	var d := DialoguePanel.new()
	add_child_autofree(d)
	d.open_for("khenti", "خنتي")
	var has_art := PortraitArt.texture_for("khenti", "calm") != null
	if has_art:
		assert_true(d.art.visible)
	else:
		assert_true(d.portrait.visible)
		assert_false(d.art.visible)
	assert_true(d.role_label.visible)
	d.show_reply("أهلاً", "afraid")
	assert_true(d.art.visible if has_art else d.portrait.visible)
