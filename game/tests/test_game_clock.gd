extends GutTest
## V3.1: game clock, action costs, slots, deadline event.


func test_actions_cost_time_and_slots_follow() -> void:
	GameState.load_era("pharaonic")
	var c := GameState.clock
	assert_eq(c.clock_text(), "06:00")
	assert_eq(GameState.slot_index, 0)
	GameState.spend_time("talk")
	assert_eq(c.minutes, 370)
	c.minutes = 480
	assert_eq(GameState.slot_index, 1)  # morning
	c.minutes = 1000
	assert_eq(GameState.slot_index, 4)  # dusk
	c.minutes = 1300
	assert_eq(GameState.slot_index, 4)  # stays on the last slot at night
	assert_true(c.is_night())


func test_deadline_fires_once_with_consequence() -> void:
	GameState.load_era("pharaonic")
	var c := GameState.clock
	c.minutes = c.deadline_at - 20
	assert_false(GameState.spend_time("talk"))
	assert_eq(c.time_left(), 10)
	assert_false(GameState.deadline_missed)
	assert_true(GameState.spend_time("travel"))  # crosses 18:00
	assert_true(GameState.deadline_missed)
	assert_true("pharaonic:deadline_missed" in GameState.timeline_manager.get_flags())
	assert_false(GameState.spend_time("travel"))  # only once
	GameState.load_era("pharaonic")  # a new run resets the clock and the miss
	assert_false(GameState.deadline_missed)
	assert_eq(GameState.clock.minutes, 360)


func test_scene_charges_time_for_actions_and_shows_hud() -> void:
	GameState.load_era("pharaonic")
	var scene: Node2D = load("res://scenes/eras/pharaonic.tscn").instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	scene.spend_time("examine")
	assert_eq(GameState.clock.minutes, 370)
	assert_true("06:10" in scene.hud.text)
	GameState.clock.minutes = GameState.clock.deadline_at - 5
	scene.spend_time("confront")
	assert_true(GameState.deadline_missed)
	assert_true("فات الميعاد" in scene.hud.text)
