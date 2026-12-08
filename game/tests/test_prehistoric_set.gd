extends GutTest
## V12.4: the prehistoric camp builds from its own models and keeps the arrival view open.


func _zones() -> Dictionary:
	return {"fire_pit": Vector3(0, 0, -5), "cave": Vector3(-48, 0, -19), "fish_rack": Vector3(56, 0, -14),
		"riverbank": Vector3(6, 0, 33), "hunting_ridge": Vector3(-30, 0, -50)}


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _build() -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var obs := PrehistoricSet.build(root, _zones(), _flat)
	return [root, obs]


func test_every_model_loads() -> void:
	for id: String in ["hut_reed", "hut_hide", "cave", "rock_0", "rock_1", "rock_2", "standing_stone", "acacia_a",
			"acacia_b", "shrub", "grass_tuft", "grass_tall", "reeds", "log_seat", "campfire", "canoe", "fish_rack",
			"granary", "spear_stand"]:
		assert_true(ResourceLoader.exists(PreProps.DIR + id + ".glb"), id)


func test_build_returns_obstacles_and_cover() -> void:
	var built := _build()
	assert_gt((built[1] as Array).size(), 20)
	var cover := 0
	for n: Node in (built[0] as Node3D).get_children():
		if n.is_in_group(PrehistoricSet.COVER_GROUP):
			cover += 1
	assert_eq(cover, 3)


func test_arrival_camera_lane_has_no_big_prop() -> void:
	var c: Vector3 = _zones()["fire_pit"]
	for o: Array in _build()[1]:
		var off: Vector2 = (o[0] as Vector2) - Vector2(c.x, c.z)
		if off.length() > 2.0:   # the fire itself is the subject of the view
			assert_false(PreProps.in_view_lane(off), "prop at %s blocks the view" % off)


func test_camera_boom_stops_short_of_a_solid() -> void:
	var off := Vector3(0, 3, 10)
	assert_eq(Realm3D.clear_boom(Vector3.ZERO, off, []), 1.0)
	var share := Realm3D.clear_boom(Vector3.ZERO, off, [[Vector2(0, 10), 2.0]])
	assert_lt(share, 0.8)
	assert_gt(share, 0.3)
