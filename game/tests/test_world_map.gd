extends GutTest
## V2.2: connected locations, journey map, NPC placement follows the clock.


func _wm(era: String) -> WorldMap:
	return WorldMap.from_era(CaseEngine.load_era_file("res://data/eras/%s.json" % era))


func test_each_era_has_5_to_8_connected_locations() -> void:
	for era in ["prehistoric", "pharaonic"]:
		var wm := _wm(era)
		assert_between(wm.order.size(), 5, 8, era)
		var seen: Array[String] = [wm.start]
		var todo: Array[String] = [wm.start]
		while not todo.is_empty():
			for n in wm.neighbors(todo.pop_back()):
				if n not in seen:
					seen.append(n)
					todo.append(n)
		assert_eq(seen.size(), wm.order.size(), "%s fully connected" % era)


func test_npc_location_follows_slots() -> void:
	var wm := _wm("pharaonic")
	assert_eq(wm.npc_location("senenmut", 0), "scribe_tent")
	assert_eq(wm.npc_location("senenmut", 3), "workers_fire")  # afternoon: gone to the dice game
	assert_eq(wm.npc_location("senenmut", 5), "scribe_tent")  # clock cycles
	assert_true("bata" in wm.npcs_at("pyramid_ramp", 1))
	assert_false("bata" in wm.npcs_at("pyramid_ramp", 0))


func test_every_object_is_placed() -> void:
	var wm := _wm("pharaonic")
	assert_eq(wm.object_location("o_lamps"), "temple_corner")
	assert_eq(wm.object_location("nope"), "")


func test_travel_only_to_neighbours_and_costs_a_slot() -> void:
	GameState.load_era("pharaonic")
	assert_eq(GameState.location, "workers_fire")
	assert_false(GameState.travel_to("temple_corner"))  # not adjacent
	assert_eq(GameState.slot_index, 0)
	assert_true(GameState.travel_to("scribe_tent"))
	assert_eq(GameState.clock.minutes, 390)  # a trip costs 30 minutes
	assert_eq(GameState.location, "scribe_tent")


func test_scene_replaces_npcs_when_travelling() -> void:
	GameState.load_era("pharaonic")
	var scene: Node2D = load("res://scenes/eras/pharaonic.tscn").instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	assert_true(scene.npc_cells.has("bata"))
	GameState.clock.minutes = 460  # 07:40 + 30 min trip = 08:10 -> morning
	assert_true(scene.travel_to("scribe_tent"))
	await get_tree().process_frame
	assert_eq(scene.npc_cells.keys(), ["senenmut"])  # morning in the tent
	var ids: Array[String] = []
	for n in get_tree().get_nodes_in_group("interactable"):
		ids.append((n as Interactable).target_id)
	assert_true("senenmut" in ids)
	assert_false("bata" in ids)
	assert_true("workers_fire" in ids and "temple_corner" in ids)  # exits are interactables


func test_journey_map_opens_and_requests_travel() -> void:
	var wm := _wm("pharaonic")
	var jm := JourneyMap.new()
	add_child_autofree(jm)
	jm.open(wm, "workers_fire", 0)
	assert_true(jm.visible)
	watch_signals(jm)
	jm._on_node("scribe_tent")
	assert_signal_emitted_with_parameters(jm, "travel_requested", ["scribe_tent"])
	assert_false(jm.visible)
