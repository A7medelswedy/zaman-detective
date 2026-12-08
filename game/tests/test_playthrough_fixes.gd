extends GutTest
## V14.4 regressions: (1) with the AI online, testimony clues and lies still come from code;
## (2) nothing a player must reach is sealed off by props.


func _online_router(era_id: String) -> AIRouter:
	GameState.load_era(era_id)
	GameState.online = true
	GameState.offline_mode = false
	var router := AIRouter.new(OfflineBank.load_for_era(era_id))
	router.remote = func(_npc: String, _text: String) -> Dictionary:  # a model that never volunteers anything
		return {"say": "الله أعلم يا غريب.", "revealed_fact_ids": [], "used_lie_ids": [], "source": "mock"}
	return router


func test_online_case_question_records_the_lie_even_if_the_model_does_not() -> void:
	var router := _online_router("prehistoric")
	var q := str(router.bank.data["intents"]["ask_about_crime"]["examples"][0])
	var res: Dictionary = await router.talk("oba", q)
	assert_eq(res["source"], "online")
	assert_true(GameState.engine.recorded_statements.any(func(s: Dictionary) -> bool: return s["lie_id"] == "l_oba_slept"))
	assert_string_contains(res["say"], str(GameState.engine.get_lie("l_oba_slept")["false_statement"]))


func test_online_testimony_clue_is_granted_once_unlocked() -> void:
	var router := _online_router("prehistoric")
	var q := str(router.bank.data["intents"]["ask_about_crime"]["examples"][0])
	GameState.engine.mark_lie_broken("l_oba_slept")
	var res: Dictionary = await router.talk("oba", q)
	assert_has(GameState.engine.owned_clues, "c_oba_confession")
	assert_string_contains(res["say"], str(GameState.engine.get_clue("c_oba_confession")["text"]))


func test_small_talk_adds_nothing() -> void:
	var router := _online_router("prehistoric")
	var res: Dictionary = await router.talk("oba", str(router.bank.data["intents"]["greet"]["examples"][0]))
	assert_eq(res["say"], "الله أعلم يا غريب.")
	assert_eq(GameState.engine.recorded_statements.size(), 0)


## The soft-lock: main bound the era id onto a signal that already sends it, so the hub never opened.
func test_finishing_a_case_leads_to_the_hub() -> void:
	var main := Main.new()
	var scene := Node.new()
	scene.add_user_signal("era_completed", [{"name": "era_id", "type": TYPE_STRING}])
	add_child_autofree(scene)
	var got: Array[String] = []
	main.era_completed.connect(func(id: String) -> void: got.append(id))
	scene.connect("era_completed", main._on_era_completed)
	add_child_autofree(main)
	scene.emit_signal("era_completed", "prehistoric")
	assert_eq(got, ["prehistoric"] as Array[String])
	var src := FileAccess.get_file_as_string("res://scripts/core/main.gd")
	assert_false(src.contains("_on_era_completed.bind("), "the signal already carries the era id")


func test_finale_always_has_an_open_choice_even_with_negative_mercy() -> void:
	var open := GameState.meta.finale_choices(-5).filter(func(c: Dictionary) -> bool: return c["available"])
	assert_gt(open.size(), 0)


func test_every_main_case_lie_can_be_broken() -> void:
	for era_id: String in ["prehistoric", "pharaonic", "fatimid"]:
		GameState.load_era(era_id)
		var data := GameState.engine.case_data
		for lie: Dictionary in data.get("lies", []):
			assert_true((data["clues"] as Array).any(func(c: Dictionary) -> bool: return lie["id"] in c.get("contradicts", [])),
				"%s has no clue against %s" % [era_id, lie["id"]])


func test_tutorial_skips_steps_already_done() -> void:
	var t := Tutorial.new()
	t.notify("confront")
	for ev: String in ["moved", "talked", "asked", "clue", "notebook"]:
		t.notify(ev)
	assert_eq(str(t.current().get("event", "")), "accuse")


func test_long_choices_keep_the_pick_window_on_screen() -> void:
	var modal := PickModal.new()
	add_child_autofree(modal)
	var long := "نسخة الصك عند القاضي: خط يشبه أسلوب أيوب، وشاهدان مجهولان النسب. ".repeat(3)
	modal.open("t", [{"label": "الدليل", "items": [{"id": "a", "text": long}]}])
	await wait_process_frames(3)
	assert_lt(modal.get_combined_minimum_size().x, 600.0)


func test_walk_grid_moves_sealed_spots_to_reachable_ground() -> void:
	var ring: Array = []  # a closed ring of obstacles around (10, 0)
	for i in 36:
		ring.append([Vector2(10, 0) + Vector2.RIGHT.rotated(TAU * i / 36.0) * 3.0, 0.6])
	var grid := WalkGrid.new(ring, Rect2(-5, -10, 25, 20), Vector2.ZERO)
	var moved := grid.reachable(Vector2(10, 0), 1.6)
	assert_gt(moved.distance_to(Vector2(10, 0)), 3.0, "inside the ring is not reachable")
	assert_eq(grid.reachable(Vector2(2, 2), 1.6), Vector2(2, 2))
	var way := grid.path(Vector2.ZERO, Vector2(2, 2))
	assert_lt(way[way.size() - 1].distance_to(Vector2(2, 2)), 0.5)


## Examining an object spends time, which may rebuild the world and free the Interactable mid-call.
func test_interact_does_not_touch_the_interactable_after_spending_time() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/era_scene.gd")
	var body := src.substr(src.find("func _interact(it: Interactable)"))
	body = body.substr(0, body.find("func _announce_items"))
	var uses := RegEx.create_from_string("\\bit\\.\\w+").search_all(body.substr(body.find("spend_time(\"examine\")")))
	assert_eq(uses.map(func(m: RegExMatch) -> String: return m.get_string()), [])
