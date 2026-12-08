extends GutTest
## Plays the pharaonic case through the UI layer (stub replies, no AI).


func _scene() -> Node2D:
	GameState.load_era("pharaonic")
	var s: Node2D = load("res://scenes/eras/pharaonic.tscn").instantiate()
	add_child_autofree(s)
	await get_tree().process_frame
	return s


func test_dialogue_thinking_and_typewriter() -> void:
	var s := await _scene()
	s.dialogue.open_for("senenmut", "سننموت")
	s.dialogue.input.text = "كنت فين؟"
	s.dialogue._send()
	assert_true(s.dialogue.thinking)
	assert_true(s.player.frozen or s._ui_open())
	s.dialogue.show_reply("أنا ماسبتش خيمتي")
	assert_false(s.dialogue.thinking)
	s.dialogue.finish_typing()
	assert_eq(s.dialogue.body.text, "أنا ماسبتش خيمتي")


func test_full_case_via_ui() -> void:
	var s := await _scene()
	var e := GameState.engine
	e.examine("o_dice")
	e.examine("o_lamps")
	for npc in ["senenmut", "neferet"]:
		await s.router.talk(npc, "كنت فين وقت الغروب")  # NPC states its lie
	assert_eq(e.recorded_statements.size(), 2)
	s._open_confront("senenmut")
	s.confront_modal.select(0, "l_senenmut_never_left")
	s.confront_modal.select(1, "c_lamp_oil")  # wrong clue
	s.confront_modal._on_confirm()
	assert_eq(e.suspicion, 1)
	s.confront_modal.select(1, "c_dice")
	s.confront_modal._on_confirm()
	assert_true("l_senenmut_never_left" in e.broken_lies)
	s._open_confront("neferet")
	s.confront_modal.select(0, "l_neferet_in_temple")
	s.confront_modal.select(1, "c_lamp_oil")
	s.confront_modal._on_confirm()
	s.notebook.toggle(e)
	assert_true(s.notebook.visible)
	assert_string_contains(s.notebook.text.text, "كذب مكشوف")
	s._open_accuse()
	s.accuse_modal.select(0, "neferet")
	s.accuse_modal.select(1, "الطمع في الذهب")
	s.accuse_modal._on_confirm()
	assert_false(e.solved)
	s.accuse_modal.select(1, "سداد دين أخوها")
	s.accuse_modal._on_confirm()
	assert_true(e.solved)
	assert_true(s.end_card.visible)
	assert_true("pharaonic" in GameState.fragments)
