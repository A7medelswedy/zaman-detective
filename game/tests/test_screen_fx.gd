extends GutTest
## V8.6 game feel: effects are skipped headless, card text, portrait idle animation.


func test_era_card_text_prefers_year_label() -> void:
	assert_eq(ScreenFX.era_card_text({"year_label": "الجيزة", "name_ar": "x"}), "الجيزة")
	assert_eq(ScreenFX.era_card_text({"name_ar": "x"}), "x")


func test_every_era_has_card_text() -> void:
	for id in ["prehistoric", "pharaonic", "fatimid"]:
		var meta: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % id).get("meta", {})
		assert_ne(ScreenFX.era_card_text(meta), "", id)


func test_effects_run_mid_immediately_headless() -> void:
	var hit := [0]
	ScreenFX.fade_through(self, func() -> void: hit[0] += 1)
	ScreenFX.portal_travel(self, func() -> void: hit[0] += 1)
	assert_eq(hit[0], 2)
	assert_null(ScreenFX.title_card(self, "a"))


func test_portrait_blinks_and_breathes() -> void:
	var p := Portrait.new()
	add_child_autofree(p)
	assert_false(p.blink)
	p._process(3.0)  # past the first blink timer
	assert_true(p.blink)
	p._process(0.2)
	assert_false(p.blink)
	assert_true(absf(p.breath_offset()) <= 1.0)


func test_feel_sfx_files_exist() -> void:
	for id in ["step", "whoosh", "portal", "page", "card"]:
		assert_true(FileAccess.file_exists("res://assets/audio/sfx_%s.wav" % id), id)
