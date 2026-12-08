extends GutTest


func test_hear_next_cycles_era_rumors() -> void:
	var r := Rumors.new()
	assert_eq(r.hear_next("pharaonic"), "r_temple_gold")
	assert_eq(r.hear_next("pharaonic"), "r_scribe_forged")
	assert_eq(r.hear_next("pharaonic"), "")


func test_tone_line_when_hostile() -> void:
	var r := Rumors.new()
	assert_eq(r.tone_line("fatimid"), "")
	r.change_trust("merchants", -2)
	assert_ne(r.tone_line("fatimid"), "")


func test_board_text_marks_verified() -> void:
	var r := Rumors.new()
	r.hear_next("fatimid")
	r.verify("r_dinar_light")
	var t := r.board_text("fatimid")
	assert_true(t.contains("[+] صحيحة"))
	assert_true(t.contains("التجار"))


func test_notebook_shows_board() -> void:
	GameState.load_era("prehistoric")
	GameState.rumors.hear_next("prehistoric")
	var nb := Notebook.new()
	add_child_autofree(nb)
	nb.refresh(GameState.engine)
	assert_true(nb.text.text.contains("لوحة الإشاعات"))


func test_archive_shows_source() -> void:
	var c := Codex.new()
	c.unlock("nile")
	var a := ArchiveScreen.new(c)
	add_child_autofree(a)
	var found := false
	for l in a.codex_list.get_children():
		if (l as Label).text.contains("المصدر"):
			found = true
	assert_true(found)
