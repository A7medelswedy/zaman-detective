class_name PharaonicSet
extends RefCounted
## Dressing for the Old Kingdom: the workers' camp, the scribe's tent, the hauling ramp, the temple
## corner, the Nile landing and the pyramids. Models: tools/blender/make_pharaonic.py.

const STONE := Color("d8c8a0")
const STONE_DARK := Color("b8a47a")
const TURQ := Color("2bb3a8")
const GOLD := Color("e0b040")

const COVER_GROUP := "ground_cover"   # hidden by the low-quality mode
## Offset of the unfinished pyramid from the camp fire: it closes the arrival view.
const RISING_OFFSET := Vector2(-64.0, -68.0)


## Returns obstacles as [Vector2 pos, float radius] in world XZ.
static func build(root: Node3D, zones: Dictionary, ground: Callable) -> Array:
	var obs: Array = []
	_pyramids(root, zones["workers_fire"], zones["pyramid_ramp"], obs)
	_tent(root, zones["scribe_tent"], ground, obs)
	_camp(root, zones["workers_fire"], ground, obs)
	_ramp(root, zones["pyramid_ramp"], ground, obs)
	_temple(root, zones["temple_corner"], ground, obs)
	_dock(root, zones["nile_dock"], ground, obs)
	_ground_cover(root, zones, ground, obs)
	return obs


static func _at(root: Node3D, c: Vector3, dx: float, dz: float, ground: Callable) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x + dx, ground.call(c.x + dx, c.z + dz), c.z + dz)
	root.add_child(n)
	return n


static func model(id: String) -> String:
	return PreProps.PHAR_DIR + id + ".glb"


## Place one of our models at an offset from `c`. `block` > 0 makes it solid.
static func _prop(root: Node3D, id: String, c: Vector3, off: Vector2, ground: Callable, yaw: float = 0.0,
		block: float = 0.0, obs: Array = [], scale: float = 1.0) -> Node3D:
	var x := c.x + off.x
	var z := c.z + off.y
	if block > 0.0:
		obs.append([Vector2(x, z), block])
	return PreProps.place(root, model(id), Vector3(x, ground.call(x, z), z), yaw, scale)


## Yaw (degrees) that turns a model's front from `off` toward the place centre.
static func _facing(off: Vector2) -> float:
	return rad_to_deg(atan2(-off.x, -off.y))


static func _palm(root: Node3D, c: Vector3, off: Vector2, ground: Callable, scale: float, obs: Array, young := false) -> void:
	var n := _at(root, c, off.x, off.y, ground)
	var id := "trees/date_palm_young" if young else "trees/date_palm_mature"
	if PhProps.file_model(n, id, Vector3.ZERO, scale, off.x * 0.7 + off.y) != null:
		obs.append([Vector2(n.position.x, n.position.z), 0.9])


static func _pyramids(root: Node3D, camp_c: Vector3, ramp_c: Vector3, obs: Array) -> void:
	# the pyramid the camp is building, with its own supply ramp turned toward the camp
	var at := Vector2(camp_c.x, camp_c.z) + RISING_OFFSET
	var rising := PreProps.place(root, model("pyramid_rising"), Vector3(at.x, -0.5, at.y), _facing(RISING_OFFSET))
	obs.append([at, 31.0])
	rising.name = "PyramidRising"
	# older, finished pyramids behind the ramp
	for spec: Array in [[Vector2(62.0, -8.0), 84.0, 54.0], [Vector2(70.0, 40.0), 22.0, 14.0], [Vector2(70.0, 56.0), 16.0, 10.0]]:
		var g := Node3D.new()
		var off: Vector2 = spec[0]
		g.position = Vector3(ramp_c.x + off.x, 0, ramp_c.z + off.y)
		root.add_child(g)
		var m := Builder3D.pyramid(g, spec[1], spec[2], Vector3(0, -1.5, 0), STONE)
		m.material_override = PreProps.material("limestone")
		if float(spec[1]) > 50.0:
			Builder3D.pyramid(g, 7.0, 5.0, Vector3(0, 48.2, 0), GOLD)
		obs.append([Vector2(g.position.x, g.position.z), float(spec[1]) * 0.55])


static func _tent(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	_prop(root, "pavilion", c, Vector2(-2.0, -5.5), ground, 12.0)
	for k: float in [-2.6, 0.0, 2.6]:
		obs.append([Vector2(c.x - 2.0 + k, c.z - 6.5), 1.8])
	var table := _at(root, c, 4.0, -1.0, ground)
	PhProps.place(table, "wooden_table_02", Vector3.ZERO, 1.5, 0.0)
	for i in 3:
		Builder3D.cyl(table, 0.07, 0.07, 0.5, Vector3(-0.6 + i * 0.55, 1.27, 0.1), Color("e7d6a8"), 8, Vector3(0, 0, 90))  # papyrus scrolls
	obs.append([Vector2(table.position.x, table.position.z), 1.5])
	_prop(root, "mat_seat", c, Vector2(4.2, -2.8), ground, 0.0, 0.5, obs)
	_prop(root, "mat_seat", c, Vector2(-1.5, -4.6), ground, 30.0)
	_prop(root, "house_b", c, Vector2(-10.0, -3.0), ground, 62.0, 2.7, obs)
	_prop(root, "house_a", c, Vector2(7.5, -10.0), ground, -30.0, 3.0, obs)
	_prop(root, "jar_stand", c, Vector2(-7.0, 2.5), ground, 80.0, 1.3, obs)
	_prop(root, "sacks", c, Vector2(7.2, 4.8), ground, 20.0, 1.0, obs)
	for i in 4:
		_palm(root, c, Vector2(-9.0 + i * 4.5, -12.0 + (i % 2) * 2.0), ground, 0.85 + 0.1 * i, obs)


static func _camp(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	var f := _at(root, c, 0.0, 0.0, ground)
	PreProps.place(root, "campfire", f.position, 0.0, 1.15)
	Builder3D.fire(f, Vector3.ZERO, true)
	obs.append([Vector2(f.position.x, f.position.z), 1.6])
	for a: float in [2.5, 3.6, 4.7, 5.8]:   # mats and low stools, open on the arrival side
		var off := Vector2(cos(a), sin(a)) * 3.2
		_prop(root, "mat_seat", c, off, ground, _facing(off), 0.5, obs)
	# a mudbrick lane closes the view behind the fire, the unfinished pyramid rising over it
	for h: Array in [["house_a", Vector2(-12.0, -5.0), 3.0], ["house_b", Vector2(-4.5, -13.0), 2.7],
			["house_a", Vector2(5.0, -12.5), 3.0], ["house_b", Vector2(-14.0, 5.5), 2.7], ["house_b", Vector2(13.5, -4.0), 2.7]]:
		var off: Vector2 = h[1]
		_prop(root, h[0], c, off, ground, _facing(off), h[2], obs)
	_prop(root, "awning", c, Vector2(-8.0, 0.0), ground, 78.0)
	_prop(root, "blocks", c, Vector2(-8.4, 0.4), ground, 70.0, 1.6, obs)
	_prop(root, "oven", c, Vector2(-5.2, 4.2), ground, 105.0, 1.3, obs)
	_prop(root, "sledge", c, Vector2(3.2, -6.0), ground, 28.0, 1.7, obs)
	_prop(root, "jar_stand", c, Vector2(-5.0, -6.8), ground, 38.0, 1.3, obs)
	_prop(root, "sacks", c, Vector2(6.8, -3.2), ground, -40.0, 1.0, obs)
	_prop(root, "bricks", c, Vector2(-10.0, 10.0), ground, 55.0, 1.6, obs)
	_prop(root, "blocks", c, Vector2(9.0, -8.0), ground, -35.0, 1.6, obs)
	for r: Vector2 in [Vector2(4.8, -4.6), Vector2(-6.4, -3.0), Vector2(-3.4, 6.4), Vector2(1.0, -8.6)]:
		_prop(root, "rubble", c, r, ground, r.x * 40.0)
	_palm(root, c, Vector2(11.5, 5.5), ground, 0.8, obs, true)
	_palm(root, c, Vector2(-17.0, -1.0), ground, 1.1, obs)
	_palm(root, c, Vector2(10.0, -15.0), ground, 1.0, obs)


static func _ramp(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	_prop(root, "ramp", c, Vector2(13.0, -2.0), ground)
	for k in 7:
		obs.append([Vector2(c.x + 2.5 + k * 3.5, c.z - 2.0), 3.2])
	_prop(root, "blocks", c, Vector2(-5.0, -8.0), ground, 8.0, 1.8, obs)
	_prop(root, "blocks", c, Vector2(-1.0, -10.5), ground, -20.0, 1.8, obs)
	_prop(root, "sledge", c, Vector2(-1.0, 5.0), ground, 6.0, 1.8, obs)
	_prop(root, "awning", c, Vector2(-9.0, -3.0), ground, 80.0)
	_prop(root, "jar_stand", c, Vector2(-9.2, -3.0), ground, 80.0, 1.3, obs)
	_prop(root, "bricks", c, Vector2(-7.0, 6.5), ground, -15.0, 1.6, obs)
	_prop(root, "sacks", c, Vector2(2.0, -7.0), ground, 60.0, 1.0, obs)
	for r: Vector2 in [Vector2(-3.5, -5.5), Vector2(0.5, 2.8), Vector2(-5.5, 2.0), Vector2(3.0, 7.0)]:
		_prop(root, "rubble", c, r, ground, r.y * 50.0)


static func _temple(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	var t := _at(root, c, 0.0, -6.0, ground)
	var floor_slab := Builder3D.box(t, Vector3(24.0, 0.7, 14.0), Vector3(0, 0.35, 0), STONE)
	floor_slab.material_override = PreProps.material("limestone")
	# painted walls close the back and both sides, so the columns stand in a court
	for k in 4:
		_prop(root, "temple_wall", c, Vector2(-9.0 + k * 6.0, -14.0), ground)
	for side: float in [-12.6, 12.6]:
		for k in 2:
			_prop(root, "temple_wall", c, Vector2(side, -11.0 + k * 6.0), ground, 90.0)
		for k in 9:
			obs.append([Vector2(c.x + side, c.z - 13.5 + k * 1.4), 0.8])
	for k in 17:
		obs.append([Vector2(c.x - 12.0 + k * 1.5, c.z - 14.0), 0.8])
	_prop(root, "pylon", c, Vector2(-16.6, 0.0), ground, 0.0, 3.2, obs)
	_prop(root, "pylon", c, Vector2(16.6, 0.0), ground, 0.0, 3.2, obs)
	for i in 6:
		var x := -8.0 + i * 3.2
		for z: float in [-4.5, 4.0]:
			if i == 2 or i == 3:
				if z > 0:
					continue
			var col := load("res://assets/3d/buildings/column_painted/scene.gltf") as PackedScene   # CC BY, Oneironauticus
			if col != null:
				var cn := col.instantiate() as Node3D
				cn.position = Vector3(x, 0.7, z)
				cn.scale = Vector3.ONE * 1.75
				t.add_child(cn)
			else:
				Builder3D.cyl(t, 0.62, 0.78, 5.2, Vector3(x, 0.7, z), STONE, 10)
				Builder3D.cyl(t, 0.95, 0.65, 0.5, Vector3(x, 5.9, z), TURQ.darkened(0.2), 10)
			obs.append([Vector2(t.position.x + x, t.position.z + z), 1.0])
	var roof := Builder3D.box(t, Vector3(24.5, 0.5, 4.2), Vector3(0, 7.5, -6.2), STONE)
	roof.material_override = PreProps.material("limestone_dark")
	for beam: Array in [[-4.5, "paint_blue"], [4.0, "paint_gold"]]:
		var b := Builder3D.box(t, Vector3(21.0, 0.8, 1.4), Vector3(0, 6.7, beam[0]), STONE)
		b.material_override = PreProps.material("limestone")
		var trim := Builder3D.box(t, Vector3(21.0, 0.25, 1.5), Vector3(0, 7.2, beam[0]), GOLD)
		trim.material_override = PreProps.material(beam[1])
	for sx: float in [-10.0, 10.0]:
		var ob := _at(root, c, sx, 3.0, ground)
		Builder3D.box(ob, Vector3(2.2, 0.5, 2.2), Vector3(0, 0.25, 0), STONE_DARK)  # pedestal
		Builder3D.box(ob, Vector3(1.6, 0.35, 1.6), Vector3(0, 0.6, 0), STONE)
		Builder3D.cyl(ob, 0.55, 0.9, 9.0, Vector3(0, 0.78, 0), STONE.darkened(0.05), 4, Vector3(0, 45, 0))
		for by: float in [2.6, 5.4, 7.6]:  # gilded bands proud of the shaft taper (r=0.9-0.35*by/9)
			var shr := 0.9 - 0.35 * by / 9.0
			Builder3D.cyl(ob, shr + 0.07, shr + 0.12, 0.22, Vector3(0, 0.78 + by, 0), GOLD, 4, Vector3(0, 45, 0), 0.5)
		Builder3D.cyl(ob, 0.0, 0.55, 1.2, Vector3(0, 9.78, 0), GOLD, 4, Vector3(0, 45, 0), 0.6)
		obs.append([Vector2(ob.position.x, ob.position.z), 1.2])
	for sx: float in [-4.0, 4.0]:
		var br := _at(root, c, sx, 0.6, ground)
		Builder3D.cyl(br, 0.3, 0.45, 1.2, Vector3.ZERO, STONE_DARK, 8)
		Builder3D.sphere(br, 0.17, Vector3(0, 1.28, 0), Color("ff8a24"), 0.8, 2.0)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb060")
		l.light_energy = 1.4
		l.omni_range = 9.0
		l.position = Vector3(0, 1.8, 0)
		l.add_to_group("flicker")
		br.add_child(l)
	var step := Builder3D.box(t, Vector3(22.0, 0.15, 0.4), Vector3(0, 0.78, 6.8), GOLD)
	step.material_override = PreProps.material("paint_gold")
	_prop(root, "jar_stand", c, Vector2(9.5, 3.0), ground, -70.0, 1.3, obs)
	_prop(root, "sacks", c, Vector2(-8.5, 3.5), ground, 15.0, 1.0, obs)
	_palm(root, c, Vector2(-15.0, 6.0), ground, 1.1, obs)
	_palm(root, c, Vector2(15.0, 7.0), ground, 0.95, obs)


static func _dock(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	PreProps.place(root, model("pier"), Vector3(c.x, 0.0, c.z + 3.0))
	var boat := PreProps.place(root, model("boat"), Vector3(c.x + 17.0, -0.95, c.z + 9.0), 14.0)
	boat.name = "Boat"
	PreProps.place(root, model("boat"), Vector3(c.x - 12.0, -0.95, c.z + 13.0), 12.0, 0.8)
	_prop(root, "jar_stand", c, Vector2(-5.5, -0.5), ground, 15.0, 1.3, obs)
	_prop(root, "sacks", c, Vector2(-3.8, 1.2), ground, 70.0, 1.0, obs)
	_prop(root, "awning", c, Vector2(-9.0, -4.0), ground, 20.0)
	_prop(root, "sacks", c, Vector2(-9.0, -4.2), ground, -30.0, 1.2, obs)
	_prop(root, "house_b", c, Vector2(9.0, -9.0), ground, -35.0, 2.7, obs)
	_prop(root, "blocks", c, Vector2(6.8, -0.8), ground, 25.0, 1.6, obs)
	_palm(root, c, Vector2(-13.0, -3.0), ground, 1.0, obs)
	_palm(root, c, Vector2(-2.5, -10.0), ground, 0.9, obs)
	_palm(root, c, Vector2(12.0, -2.0), ground, 0.7, obs, true)
	# papyrus and mud stones break up the waterline on both sides of the landing
	var rng := RandomNumberGenerator.new()
	rng.seed = 83
	var bed: Array[Transform3D] = []
	for i in 130:
		var x := rng.randf_range(-48.0, 52.0)
		var z := rng.randf_range(40.5, 44.5)
		if absf(x - c.x) < 3.5 or absf(x - c.x - 17.0) < 5.0 or absf(x - c.x + 12.0) < 4.0:
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.0))
		bed.append(Transform3D(b, Vector3(x, ground.call(x, z), z)))
	PreProps.scatter(root, "reeds", bed)
	for i in 60:
		var x := rng.randf_range(-45.0, 50.0)
		var z := rng.randf_range(40.0, 42.5)
		if absf(x - c.x) > 2.5:
			PreProps.place(root, model("rubble"), Vector3(x, ground.call(x, z) - 0.05, z), rng.randf() * 360.0)


## Stone chips and dry tufts so no stretch of sand is bare.
static func _ground_cover(root: Node3D, zones: Dictionary, ground: Callable, obs: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var thin := 0.45 if OS.has_feature("web") else 1.0
	for spec: Array in [[model("rubble"), 520, 0.2, 0.7, 60.0], ["grass_tuft", 650, 0.45, 0.8, 55.0]]:
		var list: Array[Transform3D] = []
		var centres: Array = zones.values()
		for i in int(spec[1] * thin):
			var centre: Vector3 = centres[i % centres.size()]
			var off := Vector2.from_angle(rng.randf() * TAU) * (4.0 + sqrt(rng.randf()) * 26.0)
			var x := centre.x + off.x
			var z := centre.z + off.y
			if z > 39.5 or PrehistoricSet._blocked(Vector2(x, z), obs):
				continue
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(spec[2], spec[3]))
			list.append(Transform3D(b, Vector3(x, ground.call(x, z), z)))
		var mmi := PreProps.scatter(root, spec[0], list, spec[4])
		if mmi != null:
			mmi.add_to_group(COVER_GROUP)
