class_name FatimidSet
extends RefCounted
## Dressing for Fatimid al-Qahira: spice market, qadi's court, waqf house, mosque corner, river dock.
## A walled-in city: our own houses, gates and arcades (tools/blender/make_fatimid.py) around each place,
## with streets left open towards the other places (see docs/ART_DIRECTION_V2.md).

const LIMESTONE := Color("e0cfa6")
const LIMESTONE_DARK := Color("b9a47a")
const BRICK := Color("a8643a")
const TEAL := Color("1f6b57")
const GOLD := Color("d9b04a")
const WOOD := Color("6b4a2b")
const CRIMSON := Color("9a2f2a")
const LINEN := Color("f0e6cc")
const SPICES := [Color("c9531e"), Color("e0a020"), Color("8a3a1e"), Color("6a7a2a"), Color("b8452a")]
const HOUSES := ["house_a", "house_c", "house_b", "house_e", "house_d"]
## Footprint width of each house model, for spacing and collision.
const WIDTHS := {"house_a": 6.0, "house_b": 5.0, "house_c": 6.4, "house_d": 4.4, "house_e": 5.6}


static func model(id: String) -> String:
	return PreProps.FAT_DIR + id + ".glb"


## Returns obstacles as [Vector2 pos, float radius] in world XZ.
static func build(root: Node3D, zones: Dictionary, ground: Callable) -> Array:
	var obs: Array = []
	_market(root, zones["spice_market"], ground, obs)
	_court(root, zones["qadi_court"], ground, obs)
	_house(root, zones["waqf_house"], ground, obs)
	_mosque(root, zones["mosque_corner"], ground, obs)
	_dock(root, zones["river_dock"], ground, obs)
	_streets(root, zones, ground)
	_quarters(root, zones, ground, obs)
	return obs


static func _at(root: Node3D, c: Vector3, dx: float, dz: float, ground: Callable) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(c.x + dx, 0, c.z + dz)
	n.position.y = ground.call(n.position.x, n.position.z)
	root.add_child(n)
	return n


static func _own(root: Node3D, id: String, c: Vector3, dx: float, dz: float, ground: Callable, yaw: float = 0.0) -> Node3D:
	var x := c.x + dx
	var z := c.z + dz
	return PreProps.place(root, model(id), Vector3(x, ground.call(x, z), z), yaw)


## A house with its collision circles.
static func _home(root: Node3D, id: String, pos: Vector3, yaw: float, obs: Array) -> void:
	PreProps.place(root, model(id), pos, yaw)
	var w: float = WIDTHS[id]
	var along := Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	for k: float in [-1.0, 1.0]:
		obs.append([Vector2(pos.x, pos.z) + along * (k * w * 0.24), w * 0.42])


## A row of houses from a to b (offsets from c), every front turned by `face` degrees.
static func _row(root: Node3D, c: Vector3, a: Vector2, b: Vector2, face: float, ground: Callable, obs: Array, first: int) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var used := 0.0
	var i := first
	while true:
		var id: String = HOUSES[i % HOUSES.size()]
		var w: float = WIDTHS[id]
		if used + w > length + 1.5:
			return
		var p := a + dir * (used + w * 0.5)
		var x := c.x + p.x
		var z := c.z + p.y
		_home(root, id, Vector3(x, ground.call(x, z) - 0.02, z), face, obs)
		used += w + 0.25
		i += 1


static func _gate(root: Node3D, c: Vector3, dx: float, dz: float, yaw: float, ground: Callable, obs: Array) -> void:
	var g := _own(root, "gate", c, dx, dz, ground, yaw)
	var along := Vector2(cos(deg_to_rad(yaw)), -sin(deg_to_rad(yaw)))
	for k: float in [-4.0, 4.0]:
		obs.append([Vector2(g.position.x, g.position.z) + along * k, 1.5])


## Flagstones under every place (patches share one world-space texture, so they join).
static func _streets(root: Node3D, zones: Dictionary, ground: Callable) -> void:
	var list: Array[Transform3D] = []
	for id: String in zones:
		var c: Vector3 = zones[id]
		for i in range(-4, 5):
			for j in range(-4, 5):
				if absi(i) + absi(j) > 6:
					continue
				var x := c.x + i * 4.0
				var z := c.z + j * 4.0
				if z > 37.0:
					continue
				list.append(Transform3D(Basis.IDENTITY, Vector3(x, ground.call(x, z), z)))
	PreProps.scatter(root, model("paving"), list)


## Fill the land between the places with more houses so the city never opens onto bare desert.
static func _quarters(root: Node3D, zones: Dictionary, ground: Callable, obs: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var hub: Vector3 = zones["spice_market"]
	for row in 11:
		for col in 17:
			var p := Vector2(-72.0 + col * 9.0 + rng.randf_range(-1.5, 1.5), -66.0 + row * 9.0 + rng.randf_range(-1.5, 1.5))
			var free := true
			for c: Vector3 in zones.values():
				var at := Vector2(c.x, c.z)
				if p.distance_to(at) < 23.0:
					free = false
				if c != hub:   # the street from the market to this place
					var near := Geometry2D.get_closest_point_to_segment(p, Vector2(hub.x, hub.z), at)
					if p.distance_to(near) < 6.0:
						free = false
			if not free or p.y > 29.0:
				continue
			var id: String = HOUSES[rng.randi() % HOUSES.size()]
			_home(root, id, Vector3(p.x, ground.call(p.x, p.y) - 0.05, p.y), 90.0 * (rng.randi() % 4), obs)


static func _market(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector2(-9.0 + (i / 2) * 9.0, side * 8.0)
		if PreProps.in_view_lane(at, 2.4):
			at = Vector2(-11.5, 1.0) if at.x > 4.0 else Vector2(-3.0, 13.0)   # keep the arrival view open
		var s := _at(root, c, at.x, at.y, ground)
		var col: Color = [CRIMSON, TEAL, GOLD][i % 3]
		Builder3D.box(s, Vector3(4.2, 0.9, 2.0), Vector3(0, 0.45, 0), WOOD)
		for k in 2:
			Builder3D.cyl(s, 0.07, 0.07, 2.6, Vector3(-1.9 + k * 3.8, 1.3, side * -0.9), WOOD, 6)
		for k in 6:   # striped awning (muted toward gray so dawn sun doesn't blow out the cloth)
			var base: Color = col if k % 2 == 0 else LINEN
			Builder3D.box(s, Vector3(0.7, 0.07, 2.4), Vector3(-1.75 + k * 0.7, 2.55, side * -0.1), Builder3D.canvas(base), Vector3(side * 14.0, 0, 0))
		for k in 5:   # spice mounds in bowls
			Builder3D.cyl(s, 0.28, 0.2, 0.2, Vector3(-1.6 + k * 0.8, 1.0, 0.1), LIMESTONE_DARK, 10)
			Builder3D.sphere(s, 0.26, Vector3(-1.6 + k * 0.8, 1.12, 0.1), SPICES[(i + k) % SPICES.size()], 0.7)
		obs.append([Vector2(s.position.x, s.position.z), 2.4])
		var sp := s.position
		kit(root, "Balance_Scale", sp + Vector3(-1.2, 0.9, 0.1), 0.0, 1.2, "bazaar")
		kit(root, "Lidded_Grain_Jar", sp + Vector3(1.4, 0.9, 0.0), 30.0 * i, 1.3, "bazaar")
		kit(root, "Spice_Chest", sp + Vector3(2.6, 0.0, side * -0.3), 90.0, 1.3, "bazaar")
		kit(root, "Folded_Cloth_Stack", sp + Vector3(-2.7, 0.0, 0.2), 15.0 * i, 1.4, "bazaar")
		kit(root, "Textile_Hanging_Rail", sp + Vector3(0.0, 0.0, side * 1.6), 0.0 if side > 0 else 180.0, 1.2, "bazaar")
		kit(root, "Cargo_Pannier", sp + Vector3(-3.2, 0.0, side * -1.0), 40.0, 1.4, "bazaar")
	# the square: house fronts on every side, with a street left open towards each other place
	_row(root, c, Vector2(-17.0, -16.5), Vector2(2.0, -16.5), 0.0, ground, obs, 0)
	_row(root, c, Vector2(10.0, -16.5), Vector2(19.0, -16.5), 0.0, ground, obs, 3)
	_row(root, c, Vector2(-18.0, -13.0), Vector2(-18.0, -4.0), 90.0, ground, obs, 1)
	_row(root, c, Vector2(-18.0, 4.0), Vector2(-18.0, 17.0), 90.0, ground, obs, 4)
	_row(root, c, Vector2(18.0, -13.0), Vector2(18.0, -4.0), -90.0, ground, obs, 2)
	_row(root, c, Vector2(18.0, 4.0), Vector2(18.0, 17.0), -90.0, ground, obs, 0)
	_row(root, c, Vector2(-16.0, 21.0), Vector2(-5.0, 21.0), 180.0, ground, obs, 2)
	_row(root, c, Vector2(8.0, 22.0), Vector2(19.0, 22.0), 180.0, ground, obs, 1)
	_gate(root, c, 6.0, -16.5, 0.0, ground, obs)
	_own(root, "souk_roof", c, -2.0, -11.5, ground)
	_own(root, "souk_roof", c, -13.0, -5.0, ground, 90.0)
	for l: Vector2 in [Vector2(-13.0, -12.5), Vector2(1.5, -14.0), Vector2(14.0, -12.5), Vector2(-14.5, 6.0), Vector2(14.5, 6.0)]:
		_own(root, "lantern_post", c, l.x, l.y, ground, -30.0)
	# market animals (3dassets Farm and Working Animals HD, CC0): period-correct for 1240 Cairo
	var goat := _at(root, c, 12.5, -4.5, ground)
	PhProps.file_model(goat, "animals/goat", Vector3.ZERO, 1.0, 2.9, Color(0.78, 0.72, 0.64))
	obs.append([Vector2(goat.position.x, goat.position.z), 0.7])
	var lamp := _at(root, c, 0.0, 0.0, ground)   # the square's fountain
	# V13.1: the kit fountain is plain white; give it worn limestone so it reads as stone
	Builder3D.pbr_skin(kit(root, "Ablution_Fountain", lamp.position), "Rock064", LIMESTONE_DARK, 0.8)
	obs.append([Vector2(lamp.position.x, lamp.position.z), 0.9])
	Builder3D.palm(_at(root, c, 12.0, 3.0, ground), Vector3.ZERO, 1.0, 3)


static func _court(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	# an enclosed court: the qadi's iwan at the back, arcades round the sides, houses beyond
	_own(root, "iwan", c, 0.0, -11.0, ground)
	for t in 11:
		obs.append([Vector2(c.x - 12.5 + t * 2.5, c.z - 11.0), 1.7])
	for k: float in [-1.0, 1.0]:
		_own(root, "arcade", c, k * 9.2, -11.0, ground)
		for j in 2:
			_own(root, "arcade", c, k * 14.0, -5.6 + j * 9.2, ground, -90.0 * k)
		for t in 8:
			obs.append([Vector2(c.x + k * 15.2, c.z - 9.0 + t * 2.4), 1.5])
		_own(root, "lantern_post", c, k * 6.0, -8.0, ground, 90.0 + k * 90.0)
	_row(root, c, Vector2(-15.0, -19.0), Vector2(15.0, -19.0), 0.0, ground, obs, 1)
	var d := _at(root, c, 0.0, 1.0, ground)   # raised divan with cushions
	Builder3D.box(d, Vector3(4.0, 0.5, 2.0), Vector3(0, 0.25, 0), WOOD)
	Builder3D.box(d, Vector3(3.6, 0.2, 1.7), Vector3(0, 0.6, 0), CRIMSON)
	for k in 3:
		Builder3D.box(d, Vector3(0.7, 0.35, 0.5), Vector3(-1.2 + k * 1.2, 0.85, -0.5), TEAL if k % 2 == 0 else GOLD)
	obs.append([Vector2(d.position.x, d.position.z), 2.4])


static func _house(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	# the waqf house: the tallest front in its lane, its door furniture and well in the yard
	var h := _own(root, "house_a", c, 0.0, -7.0, ground)
	h.scale = Vector3.ONE * 1.35
	for k: float in [-1.0, 1.0]:
		obs.append([Vector2(h.position.x + k * 2.0, h.position.z), 3.4])
	for k in 3:
		kit(root, "Folding_Screen_Star_lattice", h.position + Vector3(5.0 + k * 2.4, 0, 6.0))
	kit(root, "Well_Head_With_Windlass", h.position + Vector3(8.0, 0, 3.0))
	kit(root, "Pigeon_Cote", h.position + Vector3(-9.0, 0, 2.0))
	_row(root, c, Vector2(-15.0, -10.0), Vector2(-5.0, -10.0), 0.0, ground, obs, 2)
	_row(root, c, Vector2(5.0, -10.0), Vector2(15.0, -10.0), 0.0, ground, obs, 1)
	_row(root, c, Vector2(15.0, -6.0), Vector2(15.0, 14.0), -90.0, ground, obs, 0)
	_gate(root, c, -15.0, 0.0, 90.0, ground, obs)
	Builder3D.palm(_at(root, c, -7.0, 2.0, ground), Vector3.ZERO, 1.0, 5)


const KIT := "res://assets/3d/buildings/%s/%s.glb"   # CC0, 3DAssets.dev, see CREDITS.md


static func kit(root: Node3D, name: String, pos: Vector3, yaw: float = 0.0, sc: float = 1.0, dir: String = "madrasa") -> Node3D:
	var ps := load(KIT % [dir, name]) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * sc
	root.add_child(n)
	return n


static func _mosque(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	# Compact mosque from the CC0 madrasa kit: open hypostyle hall (5 bays), mihrab wall behind, domes, minaret.
	var base := _at(root, c, 0.0, -2.0, ground)
	var P := base.position
	if kit(root, "Hypostyle_Prayer_Bay", P) == null:
		return
	for k in range(-2, 3):
		if k != 0:
			kit(root, "Hypostyle_Prayer_Bay", P + Vector3(k * 3.0, 0, 0))
		kit(root, "Qibla_Wall_Section_With_Mihrab", P + Vector3(k * 3.0, 0, -2.4))
		kit(root, "Courtyard_Paving_Module", P + Vector3(k * 3.0, 0, 3.0))
	kit(root, "Glazed_Dome_On_Drum_Large", P + Vector3(0, 4.4, -0.2))
	kit(root, "Plaster_Dome_On_Drum_Small", P + Vector3(-6.0, 4.4, -0.2))
	kit(root, "Plaster_Dome_On_Drum_Small", P + Vector3(6.0, 4.4, -0.2))
	var mn := P + Vector3(10.5, 0, -0.5)   # stacked minaret: base, 3 shafts, balcony, cap
	kit(root, "Minaret_Base", mn)
	var y := 4.0
	for k in 3:
		kit(root, "Minaret_Shaft_Section", mn + Vector3(0, y, 0))
		y += 3.0
	kit(root, "Minaret_Balcony", mn + Vector3(0, y, 0))
	y += 1.8
	for k in 2:
		kit(root, "Minaret_Shaft_Section", mn + Vector3(0, y, 0))
		y += 3.0
	kit(root, "Minaret_Cap", mn + Vector3(0, y, 0))
	kit(root, "Ablution_Fountain", P + Vector3(-2.0, 0, 6.5))
	kit(root, "Courtyard_Stone_Bench", P + Vector3(4.0, 0, 7.5))
	for k in range(-2, 3):   # the hall front, not one huge circle that swallowed the arrival spot
		obs.append([Vector2(P.x + k * 3.2, P.z - 1.5), 2.4])
	_row(root, c, Vector2(-18.0, -12.0), Vector2(-9.0, -12.0), 0.0, ground, obs, 3)
	_row(root, c, Vector2(-18.0, -8.0), Vector2(-18.0, 10.0), 90.0, ground, obs, 1)
	_row(root, c, Vector2(18.0, -8.0), Vector2(18.0, 10.0), -90.0, ground, obs, 4)
	obs.append([Vector2(mn.x, mn.z), 2.4])
	obs.append([Vector2(P.x - 2.0, P.z + 6.5), 1.2])


static func _dock(root: Node3D, c: Vector3, ground: Callable, obs: Array) -> void:
	PreProps.place(root, PharaonicSet.model("pier"), Vector3(c.x + 1.0, 0.0, c.z + 3.0))
	PreProps.place(root, model("felucca"), Vector3(c.x - 10.0, -0.95, c.z + 10.0), 8.0)
	PreProps.place(root, model("felucca"), Vector3(c.x - 24.0, -0.95, c.z + 17.0), -168.0, 0.85)
	PreProps.place(root, model("felucca"), Vector3(c.x + 26.0, -0.95, c.z + 22.0), 30.0, 0.9)
	# the river warehouses, with the street from the market between them
	_row(root, c, Vector2(-26.0, -9.0), Vector2(-9.0, -9.0), 0.0, ground, obs, 2)
	_row(root, c, Vector2(11.0, -9.0), Vector2(29.0, -9.0), 0.0, ground, obs, 4)
	for k: float in [-1.0, 1.0]:
		_own(root, "lantern_post", c, k * 6.5, -1.0, ground, 90.0 + k * 90.0)
	_own(root, "souk_roof", c, -12.0, -3.0, ground)
	for spec: Array in [["sacks", -9.5, -2.5, 20.0], ["jar_stand", -13.0, -2.0, 10.0], ["sacks", 8.5, -3.5, 200.0]]:
		var x := c.x + float(spec[1])
		var z := c.z + float(spec[2])
		PreProps.place(root, PharaonicSet.model(spec[0]), Vector3(x, ground.call(x, z), z), spec[3])
		obs.append([Vector2(x, z), 1.1])
	# dock-side cargo cluster: goods coming off the boats (CC0 Desert Caravanserai and Bazaar kit)
	var pieces := [
		["Tether_Rail", -6.5, 2.0, 0.0, 1.0, 1.2],
		["Rope_Coil_Rack", -5.0, 0.4, 25.0, 1.3, 0.7],
		["Traveling_Chest", -3.6, 0.7, -15.0, 1.4, 0.6],
		["Pack_Saddle", -2.6, 1.1, 60.0, 1.4, 0.0],
		["Cargo_Pannier", 4.6, 1.3, 110.0, 1.4, 0.0],
		["Cargo_Pannier", 5.4, 0.6, 75.0, 1.2, 0.0],
		["Stable_Muck_Cart", -7.6, -2.2, 100.0, 1.4, 1.2],
	]
	for p: Array in pieces:
		var pp: Vector3 = _at(root, c, float(p[1]), float(p[2]), ground).position
		kit(root, str(p[0]), pp, float(p[3]), float(p[4]), "bazaar")
		if float(p[5]) > 0.0:
			obs.append([Vector2(pp.x, pp.z), float(p[5])])
