class_name PreProps
extends RefCounted
## Our own era models (tools/blender/make_prehistoric.py, make_pharaonic.py). The GLB files carry only
## material names; the surfaces are assigned here so every model shares one set of textures.

const DIR := "res://assets/3d/props/prehistoric/"
const PHAR_DIR := "res://assets/3d/props/pharaonic/"
const FAT_DIR := "res://assets/3d/props/fatimid/"
## Fatimid city surfaces: material -> [texture, tiles per metre, tint].
const FAT_SURFACES := {
	"plaster_white": [PHAR_DIR + "tex/plaster.png", 0.3, Color(1.08, 1.08, 1.04)],
	"plaster_ochre": [PHAR_DIR + "tex/plaster.png", 0.3, Color(1.0, 0.82, 0.58)],
	"plaster_rose": [PHAR_DIR + "tex/plaster.png", 0.3, Color(0.98, 0.74, 0.64)],
	"brick": [PHAR_DIR + "tex/mudbrick.png", 0.6, Color(1.15, 0.72, 0.56)],
	"paving": [FAT_DIR + "tex/paving.png", 0.28, Color(1, 1, 1)],
	"cloth_linen": [PHAR_DIR + "tex/linen.png", 0.5, Color(0.9, 0.86, 0.76)],
	"cloth_red": [PHAR_DIR + "tex/linen.png", 0.5, Color(0.62, 0.24, 0.18)],
	"cloth_teal": [PHAR_DIR + "tex/linen.png", 0.5, Color(0.16, 0.44, 0.38)],
	"cloth_gold": [PHAR_DIR + "tex/linen.png", 0.5, Color(0.84, 0.62, 0.24)],
}
const PLANK_TEX :="res://assets/3d/pbr/Planks040/Planks040_1K-JPG_%s.jpg"
## Pharaonic surfaces projected in world space: material -> [texture, tiles per metre, tint].
const PHAR_SURFACES := {
	"mudbrick": ["mudbrick", 0.45, Color(1, 1, 1)], "mud": ["plaster", 0.6, Color(0.6, 0.5, 0.42)],
	"plaster": ["plaster", 0.3, Color(1, 1, 1)], "limestone": ["limestone", 0.25, Color(1, 0.98, 0.94)],
	"limestone_dark": ["limestone", 0.35, Color(0.76, 0.7, 0.62)], "linen": ["linen", 0.5, Color(1, 1, 1)],
	"sack": ["linen", 1.4, Color(0.76, 0.64, 0.45)], "reedmat": ["reedmat", 0.9, Color(1, 1, 1)],
	"rope": ["reedmat", 3.0, Color(0.8, 0.7, 0.55)],
}
const PHAR_FLAT := {
	"paint_blue": Color("28508f"), "paint_red": Color("9c3e24"), "paint_teal": Color("23897e"),
	"paint_gold": Color("d0a030"), "paint_dark": Color("4a3524"), "terracotta": Color("a5603a"),
	"terracotta_dark": Color("6e3d28"), "bread": Color("c58b45"), "grain": Color("c9a24c"), "copper": Color("a8663c"),
}
const ROCK_TEX := "res://assets/3d/pbr/Rock064/Rock064_1K-JPG_%s.jpg"

## The strip between the arrival camera and the camp fire (offsets from a place's centre).
const LANE_FROM := Vector2(0.8, 1.2)
const LANE_TO := Vector2(8.0, 12.0)
const LANE_HALF := 2.6

static var _scenes: Dictionary = {}
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


static func in_view_lane(offset: Vector2, radius: float = 0.0) -> bool:
	var ab := LANE_TO - LANE_FROM
	var t := clampf((offset - LANE_FROM).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return offset.distance_to(LANE_FROM + ab * t) < LANE_HALF + radius


## `id` is a prehistoric model name, or a full res:// path to another era's model.
static func place(parent: Node3D, id: String, pos: Vector3, yaw_deg: float = 0.0, scale: float = 1.0) -> Node3D:
	if not _scenes.has(id):
		_scenes[id] = load(id if id.begins_with("res://") else DIR + id + ".glb")
	var res: PackedScene = _scenes[id]
	if res == null:
		return null
	var n := res.instantiate() as Node3D
	_dress(n)
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	return n


## Many copies of one small plant or stone in a single draw call.
static func scatter(parent: Node3D, id: String, transforms: Array[Transform3D], far: float = 0.0) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	if not _meshes.has(id):
		var probe := place(parent, id, Vector3.ZERO)
		var found := probe.find_children("*", "MeshInstance3D", true, false)
		var src := found[0] as MeshInstance3D
		var mesh := src.mesh.duplicate() as Mesh
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, src.get_surface_override_material(s))
		_meshes[id] = mesh
		parent.remove_child(probe)
		probe.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _meshes[id]
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0:
		mmi.visibility_range_end = far
	parent.add_child(mmi)
	return mmi


static func _dress(n: Node3D) -> void:
	for node: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null:
				mi.set_surface_override_material(s, material(src.resource_name))


static func material(id: String) -> StandardMaterial3D:
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if PHAR_SURFACES.has(id):
		var spec: Array = PHAR_SURFACES[id]
		m.albedo_texture = load(PHAR_DIR + "tex/" + spec[0] + ".png")
		m.albedo_color = spec[2]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * float(spec[1])
	elif PHAR_FLAT.has(id):
		m.albedo_color = PHAR_FLAT[id]
		m.roughness = 0.45 if id in ["copper", "paint_gold"] else 0.85
		m.metallic = 0.7 if id in ["copper", "paint_gold"] else 0.0
	if FAT_SURFACES.has(id):
		var f: Array = FAT_SURFACES[id]
		m.albedo_texture = load(f[0])
		m.albedo_color = f[2]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * float(f[1])
	match id:
		"lattice":
			m.albedo_texture = load(FAT_DIR + "tex/lattice.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		"wood_dark":
			_tex(m, "bark")
			m.albedo_color = Color(1.15, 0.86, 0.66)
		"glow":
			m.albedo_color = Color("ffcf7a")
			m.emission_enabled = true
			m.emission = Color("ffa83c")
			m.emission_energy_multiplier = 1.8
		"frieze":
			m.albedo_texture = load(PHAR_DIR + "tex/frieze.png")
			m.texture_repeat = true
		"plank":
			m.albedo_texture = load(PLANK_TEX % "Color")
			m.normal_enabled = true
			m.normal_texture = load(PLANK_TEX % "NormalGL")
			m.albedo_color = Color(0.82, 0.74, 0.66)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.6
		"thatch":
			_tex(m, "thatch")
		"hide":
			_tex(m, "hide")
		"hide_dark":
			_tex(m, "hide")
			m.albedo_color = Color(0.68, 0.62, 0.58)
		"bark":
			_tex(m, "bark")
		"wood":
			_tex(m, "bark")
			m.albedo_color = Color(1.7, 1.45, 1.15)
		"weave":
			_tex(m, "weave")
			m.uv1_scale = Vector3(2, 2, 1)
		"leaves":
			_tex(m, "leaves")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.backlight_enabled = true
			m.backlight = Color(0.25, 0.3, 0.08)
		"stone", "stone_dark":
			m.albedo_texture = load(ROCK_TEX % "Color")
			m.normal_enabled = true
			m.normal_texture = load(ROCK_TEX % "NormalGL")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.28
			m.albedo_color = Color(0.74, 0.62, 0.55) if id == "stone" else Color(0.42, 0.38, 0.35)
			m.cull_mode = BaseMaterial3D.CULL_BACK
		"grass":
			m.albedo_color = Color("6c8630")
		"grass_dry":
			m.albedo_color = Color("c2a85c")
		"reed":
			m.albedo_color = Color("6f8a3c")
		"dark":
			m.albedo_color = Color("120c08")
			m.roughness = 1.0
		"ash":
			m.albedo_color = Color("4a423a")
		"char":
			m.albedo_color = Color("18120e")
		"ember":
			m.albedo_color = Color("5a1c08")
			m.emission_enabled = true
			m.emission = Color("ff5a10")
			m.emission_energy_multiplier = 1.6
		"ochre":
			m.albedo_color = Color("a8431f")
		"fish":
			m.albedo_color = Color("a8917a")
			m.roughness = 0.5
			m.metallic = 0.15
		"flint":
			m.albedo_color = Color("55504a")
			m.roughness = 0.35
	_mats[id] = m
	return m


static func _tex(m: StandardMaterial3D, name: String) -> void:
	m.albedo_texture = load(DIR + "tex/" + name + ".png")
	m.texture_repeat = true
