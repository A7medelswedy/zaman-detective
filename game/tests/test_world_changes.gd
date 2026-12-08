extends GutTest
## V2.3: echoes and solved cases visibly change the world (data-driven, deterministic).


func before_each() -> void:
	GameState.fragments.clear()


func _pharaonic() -> Dictionary:
	return CaseEngine.load_era_file("res://data/eras/pharaonic.json")


func test_no_flags_no_changes() -> void:
	assert_eq(WorldChanges.active(_pharaonic(), "workers_fire", []).size(), 0)


func test_echo_flag_changes_location() -> void:
	var a := WorldChanges.active(_pharaonic(), "workers_fire", ["prehistoric:taught_fire"])
	assert_eq(a.size(), 2)
	assert_eq(WorldChanges.active(_pharaonic(), "nile_dock", ["prehistoric:taught_fire"]).size(), 0)


func test_solved_case_flag() -> void:
	GameState.award_fragment("prehistoric")
	assert_true("solved:prehistoric" in WorldChanges.current_flags())
	assert_gt(WorldChanges.active(_pharaonic(), "temple_corner", WorldChanges.current_flags()).size(), 0)


func test_scene_renders_echo() -> void:
	GameState.load_era("pharaonic")
	GameState.timeline_manager.add_flag("prehistoric:taught_fire")
	var scene: Node2D = load("res://scenes/eras/pharaonic.tscn").instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	assert_eq(scene.applied_changes.size(), 2)
