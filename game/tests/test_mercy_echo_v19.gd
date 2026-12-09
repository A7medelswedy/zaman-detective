extends GutTest
## V19: mercy can come from every era and from side cases; echoes really change the next era;
## one clue is locked behind dialogue trust (the lock is data, the wording is the LLM's).

var _saved_flags: Array[String] = []


func before_each() -> void:
	_saved_flags = GameState.timeline_manager.active_flags.duplicate()


func after_each() -> void:
	GameState.timeline_manager.active_flags = _saved_flags


func test_mercy_from_later_eras_and_side_cases() -> void:
	var m := MetaPlot.new()
	assert_eq(m.mercy_score(["pharaonic:asked_mercy"]), 1)
	assert_eq(m.mercy_score(["fatimid:asked_mercy"]), 1)
	assert_eq(m.mercy_score(["side_case:pharaonic_tura_short"]), 1, "a solved side case")
	assert_eq(m.mercy_score(["side_pre_paint"]), 1, "an answered people's question")
	assert_eq(m.mercy_score(["pharaonic:full_penalty"]), 0)
	for era in ["pharaonic", "fatimid"]:
		var d := m.decision(era)
		assert_false(d.is_empty(), era)
		for k in ["prompt_ar", "mercy_ar", "strict_ar", "mercy_result_ar", "strict_result_ar"]:
			assert_ne(str(d.get(k, "")), "", "%s %s" % [era, k])


func test_end_card_sentence_adds_the_flag_and_score_shows() -> void:
	GameState.load_era("pharaonic")
	var card := EndCard.new()
	add_child_autofree(card)
	card.show_for(GameState.engine, "ملاحظة", true)
	assert_true(card.label.text.contains("النتيجة: أدلة"), "score line")
	assert_true(card.label.text.contains("شاركها"), "share line")
	card.show_sentence("pharaonic", GameState.meta.decision("pharaonic"))
	assert_not_null(card._sentence_row)
	card.choose_sentence("pharaonic:asked_mercy", "تمام")
	assert_true(GameState.timeline_manager.get_flags().has("pharaonic:asked_mercy"))
	assert_null(card._sentence_row)


func test_fire_legend_echo_opens_merys_testimony() -> void:
	GameState.load_era("pharaonic")
	var e := GameState.engine
	e.mark_lie_broken("l_neferet_in_temple")
	assert_false(e.clue_available("c_meryt_testimony"), "locked: Meryt does not trust a stranger yet")
	GameState.timeline_manager.add_flag("prehistoric:taught_fire")   # the echo of the first era
	assert_true(e.clue_available("c_meryt_testimony"), "the fire legend raised Meryt's trust")


func test_trust_from_talk_also_opens_it() -> void:
	GameState.load_era("pharaonic")
	var e := GameState.engine
	e.mark_lie_broken("l_neferet_in_temple")
	e.trust["meryt"] = 2
	assert_true(e.clue_available("c_meryt_testimony"))


func test_echo_condition_reads_timeline_flags() -> void:
	GameState.load_era("pharaonic")
	GameState.timeline_manager.add_flag("echo:fire_legend")
	assert_true(GameState.engine.condition_met("echo:fire_legend"))


func test_end_card_rank_comes_from_the_score() -> void:
	assert_true(EndCard.rank_text(1, 3, 0, 2).contains("محقق تحت التمرين"))
	assert_true(EndCard.rank_text(3, 3, 1, 2).contains("محقق شاطر"))
	assert_true(EndCard.rank_text(3, 3, 2, 2).contains("3/3"))
	assert_true(EndCard.rank_text(3, 3, 2, 2).contains("محقق الزمن"))


func test_end_card_verification_skills_come_from_play() -> void:
	GameState.load_era("fatimid")
	var e := GameState.engine
	assert_eq(EndCard.verify_skills(e, "fatimid").size(), 0, "nothing done, nothing claimed")
	e.mark_lie_broken(str((e.case_data["lies"] as Array)[0]["id"]))
	assert_true(EndCard.verify_skills(e, "fatimid").has("قارنت شهادة بدليل وكشفت كدبة"))
	GameState.traces.append("fatimid")
	assert_eq(EndCard.verify_skills(e, "fatimid")[0], "لقيت حاجة مش من عصرها")
	GameState.traces.erase("fatimid")
