extends GutTest
## V12.4: the Pharaonic places build from our own models and keep the arrival view open.


func _zones() -> Dictionary:
	return {"workers_fire": Vector3(0, 0, 1.9), "scribe_tent": Vector3(-45, 0, -14), "pyramid_ramp": Vector3(52, 0, -5),
		"temple_corner": Vector3(6, 0, -57), "nile_dock": Vector3(0, 0, 38)}


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _build() -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var obs := PharaonicSet.build(root, _zones(), _flat)
	return [root, obs]


func test_every_model_loads() -> void:
	for id: String in ["house_a", "house_b", "pyramid_rising", "awning", "pavilion", "sledge", "blocks", "bricks",
			"jar_stand", "oven", "mat_seat", "sacks", "temple_wall", "pylon", "pier", "boat", "rubble", "ramp"]:
		assert_true(ResourceLoader.exists(PharaonicSet.model(id)), id)


func test_build_places_pyramid_and_cover() -> void:
	var built := _build()
	var root: Node3D = built[0]
	assert_not_null(root.get_node_or_null("PyramidRising"))
	assert_gt((built[1] as Array).size(), 40)
	var cover := 0
	for n: Node in root.get_children():
		if n.is_in_group(PharaonicSet.COVER_GROUP):
			cover += 1
	assert_eq(cover, 2)


func test_arrival_camera_lane_has_no_big_prop() -> void:
	var c: Vector3 = _zones()["workers_fire"]
	for o: Array in _build()[1]:
		var off: Vector2 = (o[0] as Vector2) - Vector2(c.x, c.z)
		if off.length() > 2.0:
			assert_false(PreProps.in_view_lane(off), "prop at %s blocks the view" % off)


func test_player_start_is_not_inside_a_solid() -> void:
	var obs: Array = _build()[1]
	for c: Vector3 in _zones().values():
		var start := Vector2(c.x + 2.5, c.z + 4.0)
		for o: Array in obs:
			assert_gt(start.distance_to(o[0]), float(o[1]), "start %s inside %s" % [start, o[0]])
