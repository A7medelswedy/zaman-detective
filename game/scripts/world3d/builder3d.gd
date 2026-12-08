class_name Builder3D
extends RefCounted
## Procedural low-poly building blocks. Flat-shaded, one colour per part, no outside assets.
## Every helper returns the MeshInstance3D it added so callers can tweak it.

static var _mats: Dictionary = {}


static func mat(col: Color, rough: float = 0.92, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [col.to_html(), rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


## Cloth/canvas in direct sun: desaturate and darken so near-white albedos do not clip.
static func canvas(col: Color) -> Color:
	return col.lerp(Color(0.5, 0.5, 0.5), 0.2) * 0.8


static func _put(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col, 0.92, emit)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _put(parent, m, col, pos, rot_deg)


## pos is the BASE centre; height grows upward.
static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, col: Color, seg: int = 10, rot_deg: Vector3 = Vector3.ZERO, emit: float = 0.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return _put(parent, m, col, pos + Vector3(0, h * 0.5, 0), rot_deg, emit)


static func prism(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	return _put(parent, m, col, pos + Vector3(0, size.y * 0.5, 0), rot_deg)


static func sphere(parent: Node3D, r: float, pos: Vector3, col: Color, squash: float = 1.0, emit: float = 0.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 * squash
	m.radial_segments = 10
	m.rings = 6
	return _put(parent, m, col, pos, Vector3.ZERO, emit)


## Four-sided pyramid with its base centred on pos. Faces are shaded flat.
static func pyramid(parent: Node3D, base: float, h: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = base * 0.7071
	m.height = h
	m.radial_segments = 4
	m.rings = 1
	return _put(parent, m, col, pos + Vector3(0, h * 0.5, 0), Vector3(0, 45, 0))


static func palm(parent: Node3D, pos: Vector3, scale: float = 1.0, seed_v: int = 0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = float(seed_v * 53 % 360)
	parent.add_child(n)
	var trunk := cyl(n, 0.16 * scale, 0.26 * scale, 5.2 * scale, Vector3.ZERO, Color("7a5a3a"), 7)
	trunk.rotation_degrees = Vector3(0, 0, 4)
	for i in 7:
		var a := float(i) / 7.0 * TAU
		var leaf := prism(n, Vector3(1.0 * scale, 3.2 * scale, 0.12 * scale), Vector3(0.5 * cos(a) * scale, 5.0 * scale, 0.5 * sin(a) * scale), Color("5f8a3a").lerp(Color("3f6a2a"), float(i % 3) / 3.0))
		leaf.rotation_degrees = Vector3(0, -rad_to_deg(a), 62)
	return n


## A farm/work animal from the Quaternius Ultimate Animated Animal Pack (CC0-1.0,
## quaternius.com/packs/ultimateanimatedanimals.html). The pack's models are ~4 m tall,
## so the instance is normalized to target_height meters. Plays Idle when present.
static func animal(parent: Node3D, pos: Vector3, glb_path: String, yaw: float = 0.0, target_height: float = 1.4, tint := Color.WHITE) -> Node3D:
	var scene: PackedScene = load(glb_path)
	if scene == null:
		return null
	var node: Node3D = scene.instantiate()
	var aabb := _node_aabb(node, Transform3D.IDENTITY, AABB())
	var s := target_height / maxf(aabb.size.y, 0.01)
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * s
	parent.add_child(node)
	if tint != Color.WHITE:
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(si)
				if m is StandardMaterial3D:
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = tint
					mi.set_surface_override_material(si, d)
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var names := ap.get_animation_list()
		if ap.has_animation("Idle"):
			ap.play("Idle")
		elif names.size() > 0:
			ap.play(names[0])
	return node


static func _node_aabb(n: Node, t: Transform3D, aabb: AABB) -> AABB:
	if n is MeshInstance3D:
		var local: AABB = (n as MeshInstance3D).get_aabb()
		for i in 8:
			aabb = aabb.expand(t * local.get_endpoint(i))
	var tt := t
	if n is Node3D:
		tt = t * (n as Node3D).transform
	for c in n.get_children():
		aabb = _node_aabb(c, tt, aabb)
	return aabb


## A broadleaf tree for green riverbanks: short trunk with 3 clustered canopy blobs.
static func leafy_tree(parent: Node3D, pos: Vector3, scale: float = 1.0, seed_v: int = 0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = float(seed_v * 71 % 360)
	parent.add_child(n)
	cyl(n, 0.14 * scale, 0.24 * scale, 2.4 * scale, Vector3.ZERO, Color("5e4630"), 6)
	var greens := [Color("4f7a2e"), Color("5f8a3a"), Color("3f6a26")]
	for i in 3:
		var a := float(i) / 3.0 * TAU + float(seed_v % 7)
		var c := Vector3(cos(a) * 0.55 * scale, (2.3 + 0.5 * (i % 2)) * scale, sin(a) * 0.55 * scale)
		sphere(n, 1.15 * scale, c, greens[i % 3], 0.75)
	sphere(n, 1.3 * scale, Vector3(0, 3.1 * scale, 0), greens[seed_v % 3], 0.8)
	return n


## A low leafy bush.
static func bush(parent: Node3D, pos: Vector3, scale: float = 1.0, seed_v: int = 0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var greens := [Color("4f7a2e"), Color("5f8a3a"), Color("3f6a26")]
	for i in 2:
		sphere(n, 0.6 * scale, Vector3((i - 0.5) * 0.5 * scale, 0.35 * scale, (i % 2) * 0.3 * scale), greens[(seed_v + i) % 3], 0.6)
	return n


static func rock(parent: Node3D, pos: Vector3, s: float, col: Color, seed_v: int = 0) -> MeshInstance3D:
	var mi := cyl(parent, s * 0.55, s, s * 0.9, pos + Vector3(0, -s * 0.15, 0), col, 6)
	mi.rotation_degrees.y = float(seed_v * 37 % 360)
	return mi


## A campfire: logs, ember core and stones, with a warm light that the owner flickers.
## `bare` adds only the light, for a modelled hearth (the flames come from EraLook).
static func fire(parent: Node3D, pos: Vector3, bare: bool = false) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	if not bare:
		for i in 4:
			cyl(n, 0.07, 0.09, 0.85, Vector3(0, 0.14, 0), Color("2c1b10"), 6, Vector3(72, i * 45.0, 0))
		cyl(n, 0.0, 0.17, 0.28, Vector3(0, 0.18, 0), Color("ff8a24"), 6, Vector3.ZERO, 2.4)
		for i in 6:
			var a := float(i) / 6.0 * TAU
			rock(n, Vector3(cos(a) * 0.55, 0.0, sin(a) * 0.55), 0.2, Color("6a645c"), i)
	var l := OmniLight3D.new()
	l.light_color = Color("ffa050")
	l.light_energy = 2.4
	l.omni_range = 11.0
	l.position = Vector3(0, 1.0, 0)
	l.add_to_group("flicker")
	n.add_child(l)
	return n


## V13.1: re-surface an imported model whose own materials are plain white (e.g. kit props):
## one shared triplanar PBR material, tinted, on every mesh under `node`.
static func pbr_skin(node: Node, set_id: String, tint: Color, uv_scale: float = 0.6) -> void:
	if node == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.9
	var base := "res://assets/3d/pbr/%s/%s_1K-JPG_%%s.jpg" % [set_id, set_id]
	m.albedo_texture = load(base % "Color") as Texture2D
	var nrm := load(base % "NormalGL") as Texture2D
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	for n in node.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = m


## Give every flat-coloured Builder3D mesh under `node` a triplanar PBR surface (ambientCG, CC0).
## The old colour stays as a tint, so the palette is kept but the surface gets grain, bumps and gloss.
static func pbr(node: Node, set_id: String, uv_scale: float = 0.2) -> void:
	var base := "res://assets/3d/pbr/%s/%s_1K-JPG_%%s.jpg" % [set_id, set_id]
	var alb := load(base % "Color") as Texture2D
	if alb == null:
		return
	var nrm := load(base % "NormalGL") as Texture2D
	var rgh := load(base % "Roughness") as Texture2D
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var old := mi.material_override as StandardMaterial3D
		if old == null or old.albedo_texture != null or old.emission_enabled:
			continue
		var m := old.duplicate() as StandardMaterial3D
		m.albedo_texture = alb
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * uv_scale
		if nrm != null:
			m.normal_enabled = true
			m.normal_texture = nrm
		if rgh != null:
			m.roughness_texture = rgh
		mi.material_override = m
