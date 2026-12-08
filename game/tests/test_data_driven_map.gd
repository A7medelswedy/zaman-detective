extends GutTest
## V2.1/V2.2: era scenes take cells, props, spawn and exits of the CURRENT location from the compiled era JSON.


func _scene(era: String) -> Node2D:
	GameState.load_era(era)
	var scene: Node2D = load("res://scenes/eras/%s.tscn" % era).instantiate()
	add_child_autofree(scene)
	return scene


func test_cells_props_exits_come_from_data() -> void:
	for era in ["prehistoric", "pharaonic"]:
		var scene := _scene(era)
		await get_tree().process_frame
		var loc: Dictionary = GameState.world_map.location(GameState.location)
		assert_eq(scene.grid, GameState.world_map.grid)
		assert_eq(scene.props.size(), loc["props"].size())
		assert_eq(scene.blocked_cells.size(), loc["blocked_cells"].size())
		assert_eq(scene.exits.size(), loc["exits"].size())
		assert_eq(scene.spawn_cell, Vector2i(int(loc["spawn"][0]), int(loc["spawn"][1])))


func test_npc_placed_at_data_cell() -> void:
	var scene := _scene("pharaonic")  # start = workers_fire, slot dawn: bata stands there
	await get_tree().process_frame
	var it: Interactable
	for n in get_tree().get_nodes_in_group("interactable"):
		if (n as Interactable).target_id == "bata":
			it = n
	assert_not_null(it)
	assert_eq(it.position, scene.tile_layer.map_to_local(scene.npc_cells["bata"]))
