extends GutTest
## Smoke test: the pharaonic era scene builds the start location, a player, and y-sort.


func test_scene_builds_and_interacts() -> void:
	GameState.load_era("pharaonic")
	var scene: Node2D = load("res://scenes/eras/pharaonic.tscn").instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	var items := get_tree().get_nodes_in_group("interactable")
	assert_eq(items.size(), 7, "start location at dawn: 2 npcs (bata, hori) + 2 objects (dice, Forger trace) + 3 exits")
	assert_true(scene.world.y_sort_enabled)
	assert_not_null(scene.player)
	assert_false(scene._is_walkable(scene.tile_layer.map_to_local(Vector2i(6, 6))))
	assert_true(scene._is_walkable(scene.player.global_position))
	var dice: Interactable
	for n in items:
		if (n as Interactable).target_id == "o_dice":
			dice = n
	scene._interact(dice)
	assert_true("c_dice" in GameState.engine.owned_clues)
