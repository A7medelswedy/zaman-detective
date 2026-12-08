class_name PrehistoricSet
extends RefCounted
## Dressing for the Neolithic Nabta-style camp: fire and huts, the painted cave, the fish racks,
## the reed bank, the standing stones, and the ground cover between them.
## Models: tools/blender/make_prehistoric.py (see docs/ART_DIRECTION_V2.md).

const COVER_GROUP := "ground_cover"   # hidden by the low-quality mode


## Returns obstacles as [Vector2 pos, float radius] in world XZ.
static func build(root: Node3D, zones: Dictionary, ground: Callable) -> Array:
	var obs: Array = []
	_fire_pit(root, zones["fire_pit"], ground, obs)
	_cave(root, zones["cave"], ground, obs)
	_fish_rack(root, zones["fish_rack"], ground, obs)
	_riverbank(root, zones["riverbank"], ground, obs)
	_ridge(root, zones["hunting_ridge"], ground, obs)
	_horizon(root, ground)
	_ground_cover(root, zones, ground, obs)
	return obs


## Place a model at an offset from `c`, standing on the ground. `block` > 0 makes it solid.
static func _prop(root: Node3D, id: String, c: Vector3, off: Vector2, ground: Callable, yaw: float = 0.0,
		scale: float = 1.0, block: float = 0.0, obs: Array = []) -> Node3D:
	var x := c.x + off.x
	var z := c.z + off.y
	if block > 0.0:
		obs.append([Vector2(x, z), block])
	return PreProps.place(root, id, Vector3(x, ground.call(x, z), z), yaw, scale)


static func _at(root: Node3D, c: Vector3, dx: float, dz: float, ground: Callable) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x + dx, 0, c.z + dz)
	n.position.y = ground.call(n.position.x, n.position.z)
	root.add_child(n)
	return n


## Yaw (degrees) that turns a model's front from `off` toward the place centre.
static func _facing(off: Vector2) -> float:
	return rad_to_deg(atan2(-off.x, -off.y))


static func _hearth(root: Node3D, c: Vector3, off: Vector2, ground: Callable, scale: float, obs: Array) -> void:
	var f := _prop(root, "campfire", c, off, ground, 0.0, scale, 1.3 * scale, obs)
	Builder3D.fire(root, f.position, true)


static func _fire_pit(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	_hearth(root, c, Vector2.ZERO, ground, 1.35, obs)
	# the huts stand in an arc BEHIND the fire as seen on arrival, doors toward it
	var huts := [["hut_reed", Vector2(-10.5, -3.0), 1.1], ["hut_hide", Vector2(-6.5, -10.5), 1.0],
		["hut_reed", Vector2(2.5, -12.5), 1.2], ["hut_hide", Vector2(11.0, -6.0), 0.95], ["hut_reed", Vector2(-12.0, 7.5), 0.95]]
	for h: Array in huts:
		var off: Vector2 = h[1]
		_prop(root, h[0], c, off, ground, _facing(off), h[2], 2.6 * float(h[2]), obs)
	for k in 4:   # log seats around the fire, one gap left on the arrival side
		var a: float = [2.6, 3.7, 4.8, 5.9][k]
		var off := Vector2(cos(a), sin(a)) * 3.4
		_prop(root, "log_seat", c, off, ground, _facing(off), 1.1, 0.5, obs)
	for g: Array in [[Vector2(-9.2, 1.2), 1.0], [Vector2(-10.2, 2.4), 0.8], [Vector2(-8.8, 2.9), 0.65], [Vector2(6.8, -8.2), 0.9]]:
		_prop(root, "granary", c, g[0], ground, 0.0, g[1], 0.65 * float(g[1]), obs)
	_prop(root, "spear_stand", c, Vector2(7.5, -1.5), ground, -60.0, 1.0, 1.1, obs)
	FatimidSet.kit(root, "Hide_Stretching_Frame", _at(root, c, -6.8, 5.2, ground).position, 55.0, 1.25, "prehist")
	obs.append([Vector2(c.x - 6.8, c.z + 5.2), 1.2])
	_prop(root, "fish_rack", c, Vector2(-1.5, -7.4), ground, 8.0, 0.55, 1.8, obs)
	# cooking hearth with a spit
	var spit := _at(root, c, -5.0, 1.0, ground)
	for sx in [-0.8, 0.8]:
		Builder3D.pbr(Builder3D.cyl(spit, 0.05, 0.05, 1.1, Vector3(sx, 0, 0), Color("6b4a2b"), 6), "Planks040", 0.8)
	Builder3D.cyl(spit, 0.035, 0.035, 1.9, Vector3(0, 0.1, 0), Color("4a3220"), 6, Vector3(0, 0, 90)).position.y = 1.05
	_hearth(root, c, Vector2(-5.0, 1.0), ground, 0.55, obs)
	for t: Array in [["acacia_a", Vector2(-17.0, -8.0), 1.45], ["acacia_b", Vector2(-1.0, -19.0), 1.7], ["acacia_a", Vector2(12.0, -15.0), 1.2],
			["acacia_b", Vector2(-19.0, 5.0), 1.5], ["acacia_a", Vector2(18.0, -2.0), 1.3]]:
		_prop(root, t[0], c, t[1], ground, float((t[1] as Vector2).x) * 23.0, t[2], 0.5, obs)
	for s: Array in [["shrub", Vector2(-13.0, -7.5)], ["shrub", Vector2(-2.5, -15.0)], ["shrub", Vector2(8.0, -11.5)],
			["shrub", Vector2(13.5, 1.0)], ["shrub", Vector2(-13.5, 1.5)], ["rock_0", Vector2(-9.0, -8.0)], ["rock_2", Vector2(10.0, -10.5)],
			["rock_1", Vector2(12.5, 4.5)], ["reeds", Vector2(-14.0, 11.0)]]:
		_prop(root, s[0], c, s[1], ground, float((s[1] as Vector2).y) * 41.0, 1.2)


static func _cave(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	var yaw := 32.0
	var base := Vector2(-4.0, -7.5)
	_prop(root, "cave", c, base, ground, yaw, 1.05)
	var side := Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	var back := Vector2(-sin(deg_to_rad(yaw)), -cos(deg_to_rad(yaw)))
	for k: float in [-5.8, -2.0, 2.0, 5.8]:
		var p := base + side * k + back * 0.8
		obs.append([Vector2(c.x + p.x, c.z + p.y), 3.0 if absf(k) > 3.0 else 2.4])
	_hearth(root, c, Vector2(-0.6, -1.6), ground, 0.65, obs)
	for s: Array in [["granary", Vector2(-6.2, 0.2), 0.7], ["log_seat", Vector2(1.4, -0.6), 1.0], ["rock_1", Vector2(5.8, -4.0), 1.3],
			["shrub", Vector2(-10.5, 0.5), 1.4], ["shrub", Vector2(6.8, -8.0), 1.6], ["grass_tall", Vector2(-8.0, 1.8), 1.4],
			["acacia_a", Vector2(-15.0, -9.0), 1.5], ["acacia_b", Vector2(9.0, -14.0), 1.8], ["spear_stand", Vector2(-8.0, -1.8), 0.9]]:
		_prop(root, s[0], c, s[1], ground, float((s[1] as Vector2).x) * 31.0, s[2])


static func _fish_rack(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	_prop(root, "fish_rack", c, Vector2.ZERO, ground, 14.0, 1.0)
	obs.append([Vector2(c.x - 1.9, c.z + 0.5), 1.5])
	obs.append([Vector2(c.x + 1.9, c.z - 0.5), 1.5])
	var smoke := _at(root, c, 5.6, -1.0, ground)
	FatimidSet.kit(root, "Hide_Smokehouse_Shell", smoke.position, 205.0, 1.0, "prehist")
	obs.append([Vector2(smoke.position.x, smoke.position.z), 1.7])
	FatimidSet.kit(root, "Clay_Pot_Drying_Rack", _at(root, c, -5.2, 2.4, ground).position, 100.0, 1.0, "prehist")
	_hearth(root, c, Vector2(-1.8, 4.2), ground, 0.7, obs)
	_prop(root, "hut_hide", c, Vector2(-8.5, -7.0), ground, 50.0, 0.95, 2.5, obs)
	_prop(root, "hut_reed", c, Vector2(2.0, -10.0), ground, -10.0, 0.9, 2.4, obs)
	for s: Array in [["granary", Vector2(-4.4, -2.2), 0.8], ["log_seat", Vector2(1.6, 4.4), 1.0], ["acacia_a", Vector2(11.0, -8.0), 1.4],
			["acacia_b", Vector2(-14.0, 2.0), 1.6], ["shrub", Vector2(8.5, 3.0), 1.3], ["rock_0", Vector2(-9.0, 5.0), 1.1]]:
		_prop(root, s[0], c, s[1], ground, float((s[1] as Vector2).y) * 53.0, s[2])


static func _riverbank(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# a thick bed of papyrus along the whole waterline, plus stands framing the landing
	var bed: Array[Transform3D] = []
	for k in 150:
		var x := rng.randf_range(-45.0, 55.0)
		var z := rng.randf_range(40.0, 44.5)
		if PreProps.in_view_lane(Vector2(x - c.x, z - c.z), 0.5):
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.25))
		bed.append(Transform3D(b, Vector3(x, ground.call(x, z), z)))
	PreProps.scatter(root, "reeds", bed)
	for off: Vector2 in [Vector2(-8.5, 1.0), Vector2(-6.5, 4.5), Vector2(-10.0, 6.0), Vector2(-4.8, 7.0), Vector2(12.0, 5.0),
			Vector2(14.0, 2.0), Vector2(-12.5, 2.5), Vector2(-3.0, -8.5), Vector2(-1.5, -9.2)]:
		_prop(root, "reeds", c, off, ground, off.x * 37.0, rng.randf_range(0.8, 1.1))
	_prop(root, "canoe", c, Vector2(5.8, 1.5), ground, -22.0, 1.0, 1.9, obs)
	_prop(root, "log_seat", c, Vector2(-3.6, -2.4), ground, 40.0, 1.2, 0.6, obs)
	FatimidSet.kit(root, "Clay_Pot_Drying_Rack", _at(root, c, 8.5, -3.5, ground).position, 60.0, 0.9, "prehist")
	for s: Array in [["rock_0", Vector2(-4.2, 1.2), 0.9], ["rock_2", Vector2(9.5, 4.0), 0.8], ["granary", Vector2(4.0, -4.2), 0.6]]:
		_prop(root, s[0], c, s[1], ground, 20.0, s[2])
	# palms on the bank, inland of the waterline (3dassets Desert Canyons and Oases, CC0)
	var py := _at(root, c, -9.5, -1.5, ground)
	PhProps.file_model(py, "trees/date_palm_young", Vector3.ZERO, 0.6, 1.8)
	obs.append([Vector2(py.position.x, py.position.z), 0.8])
	var pd := _at(root, c, 11.0, -2.0, ground)
	PhProps.file_model(pd, "trees/date_palm_dead", Vector3.ZERO, 0.85, 5.2)
	obs.append([Vector2(pd.position.x, pd.position.z), 0.6])


static func _ridge(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	for k in 7:   # standing stones in a ring (inspired by Nabta Playa)
		var a := float(k) / 7.0 * TAU
		var off := Vector2(cos(a), sin(a)) * 4.5
		var st := _prop(root, "standing_stone", c, off, ground, _facing(off), 0.75 + float(k % 3) * 0.18, 0.7, obs)
		st.rotation_degrees.z = 3.0 * float(k % 3 - 1)   # slight weathered lean
	for k in 8:
		var off := Vector2(-9.0 + k * 2.5, -8.0 + (k % 3) * 1.6)
		_prop(root, "rock_%d" % (k % 3), c, off, ground, k * 67.0, 1.4 + (k % 3) * 0.5, 1.3 + (k % 3) * 0.4, obs)


## Far sandstone outcrops so the land does not simply stop at a straight line.
static func _horizon(root: Node3D, ground: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for k in 26:
		var x := -95.0 + k * 8.5 + rng.randf_range(-3.0, 3.0)
		var z := rng.randf_range(-72.0, -62.0)
		if k % 4 == 0:   # side walls
			x = -84.0 if k % 8 == 0 else 98.0
			z = rng.randf_range(-45.0, 25.0)
		var n := PreProps.place(root, "rock_%d" % (k % 3), Vector3(x, ground.call(x, z) - 0.5, z), rng.randf() * 360.0)
		n.scale = Vector3(rng.randf_range(6.0, 11.0), rng.randf_range(4.0, 10.0), rng.randf_range(5.0, 8.0))


## Grass, tall tufts and pebbles. Bare trodden earth is left around fires and doors.
static func _ground_cover(root: Node3D, zones: Dictionary, ground: Callable, obs: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var thin := 0.45 if OS.has_feature("web") else 1.0
	for spec: Array in [["grass_tuft", 3600, 0.6, 1.25, 55.0], ["grass_tall", 700, 0.7, 1.4, 75.0], ["rock_1", 260, 0.05, 0.16, 40.0]]:
		var list: Array[Transform3D] = []
		var centres: Array = zones.values()
		for i in int(spec[1] * thin):
			var centre: Vector3 = centres[i % centres.size()]
			var off := Vector2.from_angle(rng.randf() * TAU) * (sqrt(rng.randf()) * 30.0)
			var x := centre.x + off.x
			var z := centre.z + off.y
			if z > 39.5 or (off.length() < 5.0 and rng.randf() < 0.85) or _blocked(Vector2(x, z), obs):
				continue
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(spec[2], spec[3]))
			list.append(Transform3D(b, Vector3(x, ground.call(x, z), z)))
		var mmi := PreProps.scatter(root, spec[0], list, spec[4])
		if mmi != null:
			mmi.add_to_group(COVER_GROUP)


static func _blocked(p: Vector2, obs: Array) -> bool:
	for o: Array in obs:
		if p.distance_to(o[0]) < float(o[1]) * 0.85:
			return true
	return false
