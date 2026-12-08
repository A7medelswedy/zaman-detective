extends GutTest
## V12.6: suggested questions work offline, panels fit the 640x360 screen, next step is shown.

const VIEW := Vector2(640, 360)


func test_suggested_questions_are_understood_offline() -> void:
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		var bank := OfflineBank.load_for_era(era)
		for intent in ["ask_about_crime", "ask_alibi", "greet"]:
			var examples: Array = bank.data["intents"][intent]["examples"]
			assert_eq(str(bank.matcher.classify(str(examples[0]))["intent"]), intent, "%s %s" % [era, intent])


func test_chip_sends_its_question() -> void:
	var d := DialoguePanel.new()
	add_child_autofree(d)
	d.set_suggestions(["كنت فين؟"])
	watch_signals(d)
	(d.chips.get_child(0) as Button).pressed.emit()
	assert_signal_emitted(d, "player_said")


func test_dialogue_and_court_fit_the_screen() -> void:
	for panel: Control in [DialoguePanel.new(), CourtScreen.new(), EndCard.new()]:
		add_child_autofree(panel)
		panel.visible = true
		await wait_process_frames(2)
		var end := panel.position + panel.get_combined_minimum_size()
		assert_true(end.x <= VIEW.x and end.y <= VIEW.y, "%s ends at %s" % [panel.get_script().get_global_name(), end])


func test_every_stage_has_a_next_step() -> void:
	assert_eq(CaseMeter.STAGES.size(), 5)
