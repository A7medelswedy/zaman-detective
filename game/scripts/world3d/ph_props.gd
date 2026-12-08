class_name PhProps
extends RefCounted
## Real modelled props from Poly Haven (CC0, 1K textures), placed around each
## zone. Credits: assets/3d/CREDITS.md. Models are in real-world metres.

const DIR := "res://assets/3d/props/ph/%s/%s.gltf"

## Clutter per era: model id -> relative weight. Chosen to suit the period.
const CLUTTER := {
	"pharaonic": {"ceramic_pot": 3, "ceramic_vase_02": 2, "wicker_basket_01": 2, "folding_wooden_stool": 1},
	"fatimid": {"brass_pot_01": 2, "brass_vase_01": 2, "ceramic_vase_01": 2, "wicker_basket_02": 2, "wooden_barrels_01": 1, "wooden_crate_01": 2, "wooden_lantern_01": 1, "brass_diya_lantern": 1},
	"prehistoric": {"ceramic_pot": 2, "wicker_basket_01": 2, "tree_stump_01": 1},
}
const BOULDERS := ["boulder_01", "rock_09", "namaqualand_boulder_02"]

static var _cache: Dictionary = {}


## Single-file GLB props (3dassets.dev packs, CC0): animals and trees.
const FILE_DIR := "res://assets/3d/props/%s.glb"


static func file_model(parent: Node3D, rel: String, pos: Vector3, scale: float, yaw: float, tint := Color.WHITE) -> Node3D:
	if not _cache.has(rel):
		_cache[rel] = load(FILE_DIR % rel)
	var res: PackedScene = _cache[rel]
	if res == null:
		return null
	var n := res.instantiate() as Node3D
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	if tint != Color.WHITE:
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(s)
				if m is StandardMaterial3D:
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = tint
					mi.set_surface_override_material(s, d)
	return n


static func place(parent: Node3D, id: String, pos: Vector3, scale: float, yaw: float) -> Node3D:
	if not _cache.has(id):
		_cache[id] = load(DIR % [id, id])
	var res: PackedScene = _cache[id]
	if res == null:
		return null
	var n := res.instantiate() as Node3D
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	return n


## Scatter clutter in a ring around a zone centre. Deterministic per zone.
static func clutter_around(parent: Node3D, era: String, centre: Vector3, ground: Callable, seed_value: int, count: int) -> void:
	var table: Dictionary = CLUTTER.get(era, {})
	if table.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bag: Array = []
	for id: String in table:
		for i in int(table[id]):
			bag.append(id)
	for i in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.5, 9.0)
		var x := centre.x + cos(a) * r
		var z := centre.z + sin(a) * r
		var id: String = bag[rng.randi() % bag.size()]
		if era != "fatimid" and PreProps.in_view_lane(Vector2(x - centre.x, z - centre.z), 0.5):
			continue
		place(parent, id, Vector3(x, ground.call(x, z), z), rng.randf_range(0.9, 1.15) * (2.2 if id == "boulder_01" else 1.0), rng.randf() * TAU)


## Boulders for the open ground between zones.
static func boulder(parent: Node3D, pos: Vector3, scale: float, rng: RandomNumberGenerator) -> void:
	place(parent, BOULDERS[rng.randi() % BOULDERS.size()], pos, scale, rng.randf() * TAU)
