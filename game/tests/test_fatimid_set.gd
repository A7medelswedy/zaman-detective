extends GutTest
## V12.4: the Fatimid city builds from our own models, keeps the arrival view open and never walls in a start.


func _zones() -> Dictionary:
	return {"spice_market": Vector3(0, 0, 0), "qadi_court": Vector3(-48.1, 0, -19), "waqf_house": Vector3(55.9, 0, -9.5),
		"mosque_corner": Vector3(6.5, 0, -52.25), "river_dock": Vector3(0, 0, 36.1)}


func _flat(_x: float, _z: float) -> float:
	return 0.0


func _build() -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	return FatimidSet.build(root, _zones(), _flat)


func test_every_model_loads() -> void:
	for id: String in ["house_a", "house_b", "house_c", "house_d", "house_e", "gate", "arcade", "iwan", "souk_roof",
			"lantern_post", "paving", "felucca"]:
		assert_true(ResourceLoader.exists(FatimidSet.model(id)), id)


func test_player_start_is_not_inside_a_solid() -> void:
	var obs := _build()
	for c: Vector3 in _zones().values():
		var start := Vector2(c.x + 2.5, c.z + 4.0)
		for o: Array in obs:
			assert_gt(start.distance_to(o[0]), float(o[1]), "start %s inside %s" % [start, o[0]])


func test_arrival_camera_lane_has_no_big_prop() -> void:
	var c: Vector3 = _zones()["spice_market"]
	for o: Array in _build():
		var off: Vector2 = (o[0] as Vector2) - Vector2(c.x, c.z)
		if off.length() > 2.0:
			assert_false(PreProps.in_view_lane(off), "prop at %s blocks the view" % off)


func test_every_place_is_reachable_on_foot_from_the_market() -> void:
	# flood fill over a 1 m grid with the player's collision radius
	var obs := _build()
	var blocked := {}
	for o: Array in obs:
		var c: Vector2 = o[0]
		var r: float = float(o[1]) + 0.45
		for x in range(floori(c.x - r), ceili(c.x + r) + 1):
			for z in range(floori(c.y - r), ceili(c.y + r) + 1):
				if Vector2(x, z).distance_to(c) < r:
					blocked[Vector2i(x, z)] = true
	var start := Vector2i(2, 4)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if q.x < -73 or q.x > 75 or q.y < -57 or q.y > 44 or seen.has(q) or blocked.has(q):
				continue
			seen[q] = true
			queue.append(q)
	for id: String in _zones():
		var c: Vector3 = _zones()[id]
		assert_true(seen.has(Vector2i(roundi(c.x + 2.5), roundi(c.z + 4.0))), "no way to " + id)
