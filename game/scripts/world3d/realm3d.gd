class_name Realm3D
extends Node3D
## 3D presentation of an era: one open area, every place of the era laid out by its journey-map
## position, people and clue objects standing where the case data puts them.
## All rules (clues, lies, accusation, clock) stay in the existing core. This node only shows and
## reports "the player pressed E next to X" and "the player walked into place Y".

signal activated(kind: String, target_id: String)
signal focus_changed(kind: String, target_id: String)
signal zone_entered(loc_id: String)
signal collected(kind: String, item_id: String)  # ground pickup walked over
signal flashback(fid: String)  # walked into a memory trigger (scenario web)
signal fast_travel_requested  # big map's fast-travel button: era_scene opens the journey map
signal slow_fallback_requested

const WORLD_W := 130.0
const WORLD_D := 95.0
const ZONE_RADIUS := 12.0
const REACH := 2.8
const WALK_SPEED := 4.6
const RUN_SPEED := 7.4   # hold Shift (or the gamepad shoulder button)
const CAM_STICK_SPEED := 2.2
var quality_high := true
var quality := QualityAuto.new()
var _auto_quality := false   # off in QA captures and probes that force a level
const CELL_M := 1.45

const DONKEY_GLB := "res://assets/3d/props/animals/donkey.glb"
const DONKEY_TINT := Color(0.62, 0.55, 0.47)
const BULL_GLB := "res://assets/3d/models/animals/Bull.glb"
const WATER_Y := -0.6

# slot -> [sun elevation deg, azimuth deg, colour, energy, ambient energy] (legacy, maps onto the 24h cycle)
const SUN := {
	"dawn": [14.0, 80.0, Color("ffb878"), 1.25, 0.32],
	"morning": [38.0, 110.0, Color("ffe6bc"), 1.35, 0.34],
	"noon": [68.0, 160.0, Color("fff3d8"), 1.4, 0.36],
	"afternoon": [40.0, 235.0, Color("ffd49a"), 1.3, 0.34],
	"dusk": [9.0, 275.0, Color("ff9a60"), 1.1, 0.3],
}

## Automatic day/night cycle: 24h keyframes the in-game clock interpolates between.
## hour -> [sun elevation, sun azimuth, light colour, light energy, ambient energy, sky top, sky horizon, fog]
const TOD_KEYS: Array[float] = [0.0, 4.5, 6.2, 8.0, 11.5, 15.0, 17.6, 19.2, 21.0, 24.0]
const TOD: Array = [
	[26.0, 300.0, Color("8a92c4"), 0.30, 0.13, Color("0b1026"), Color("232c4e"), Color("141a30")],   # midnight (moon)
	[18.0, 40.0, Color("8a92c4"), 0.30, 0.14, Color("141a36"), Color("3c3a5e"), Color("1a2038")],   # pre-dawn
	[10.0, 80.0, Color("ffb878"), 1.15, 0.28, Color("4a5f9e"), Color("ffb37a"), Color("e8a06a")],   # dawn
	[32.0, 108.0, Color("ffe6bc"), 1.32, 0.42, Color("5a86c0"), Color("f2d8a8"), Color("f0d4a8")],  # morning
	[66.0, 165.0, Color("fff3d8"), 1.40, 0.45, Color("4f8ad0"), Color("e8e2c8"), Color("f0e2c0")],  # noon
	[38.0, 232.0, Color("ffd49a"), 1.28, 0.42, Color("5583c2"), Color("f0cda0"), Color("ecd2a2")],  # afternoon
	[7.0, 275.0, Color("ff9a60"), 1.05, 0.27, Color("3a4f8a"), Color("ff9a60"), Color("e89a68")],   # dusk
	[14.0, 292.0, Color("8a92c4"), 0.34, 0.15, Color("1c2444"), Color("6a4a5e"), Color("262038")],  # nightfall
	[24.0, 310.0, Color("8a92c4"), 0.30, 0.13, Color("0d1230"), Color("232c4e"), Color("161a30")],  # night
	[26.0, 300.0, Color("8a92c4"), 0.30, 0.13, Color("0b1026"), Color("232c4e"), Color("141a30")],   # wraps to midnight
]

var era_id := ""
var frozen := false
var zones: Dictionary = {}          # loc_id -> Vector3 centre
var obstacles: Array = []           # [Vector2 xz, radius]
var player: Actor3D
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var look: EraLook
var actors: Dictionary = {}         # npc_id -> Actor3D
var _base_yaw: Dictionary = {}  # npc id -> spot facing, restored when the player walks away
var _wander: Dictionary = {}  # npc id -> {home, target, wait, walking, rng}: the daily-routine drift
var _pickups: Array = []      # {node, kind, id}: coins, relic shards and ground papers
static var _papers_seen: Dictionary = {}  # session memory: a paper read once stays read
static var _flash_seen: Dictionary = {}    # session memory: a flashback fires once
var _flash_zones: Array = []               # {id, pos, r}: memory triggers from era data


static func mark_paper_seen(pid: String) -> void:
	_papers_seen[pid] = true


static func mark_flash_seen(fid: String) -> void:
	_flash_seen[fid] = true
var _nav: NavOverlay          # compass strip + minimap (Arabic place names)

## Panels sit under the nav canvas layer; hide the nav while a panel is open.
func set_nav_visible(v: bool) -> void:
	if _nav != null:
		_nav.visible = v
var points: Array = []              # {kind, id, name, pos: Vector3, node: Node3D}
var walk: WalkGrid                  # ground connected to the arrival point (obstacles are static)
var nearest: Dictionary = {}
var _noise := FastNoiseLite.new()
var _yaw := 0.6
var _pitch := 0.30
var _dist := 7.2
var _pos := Vector3.ZERO
var _moving := false
var _step_t := 0.12
const STEP_WALK := 0.46   # seconds between footsteps while walking
const STEP_RUN := 0.32


func is_moving() -> bool:
	return _moving
var _t := 0.0
var _night := 0.0                  # 0 day, 1 night: drives fire glow and torches
var _tod_lock := false             # ZAMAN_DEBUG_TOD pins the sky for QA screenshots
var _current_zone := ""
var _actor_root: Node3D
var _looks: Dictionary = Looks3D.LOOKS
var _warming := false            # web: the era's shaders are being compiled a few per frame


## Set when the frame rate stayed too low even in light 3D: 2D for the rest of this session.
static var fell_back := false
static var _web_mode := "?"   # cached ?mode= of the page URL


static func enabled() -> bool:
	if DisplayServer.get_name() == "headless":
		return false  # tests stay light and deterministic
	if fell_back:
		return false
	return wants_3d(OS.has_feature("web"), web_mode(), OS.has_feature("zaman2d"), OS.has_environment("ZAMAN_2D"))


## V24 (owner: "the game is the 3D game"): 3D everywhere, the browser included. Only the old Web2D preset
## (no 3D assets), ZAMAN_2D, or an explicit ?mode=2d give the flat view.
static func wants_3d(is_web: bool, mode: String, flat_build: bool, flat_env: bool) -> bool:
	if flat_build or flat_env:
		return false
	return true  # V24 (owner): no 2D for players: ?mode=2d is ignored; only the dev env ZAMAN_2D / the old Web2D preset


static func web_mode() -> String:
	if _web_mode == "?":
		_web_mode = ""
		if OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('mode') || ''", true)
			_web_mode = str(v).to_lower() if v != null else ""
	return _web_mode


func build(p_era: String) -> void:
	ensure_actions()
	era_id = p_era
	Icons.era_flavor = era_id  # era-flavored icon variants when present
	_noise.seed = 7
	_noise.frequency = 0.035
	_layout_zones()
	_make_environment()
	_make_terrain()
	match era_id:
		"pharaonic":
			obstacles = PharaonicSet.build(self, zones, Callable(self, "ground_y"))
		"fatimid":
			obstacles = FatimidSet.build(self, zones, Callable(self, "ground_y"))
		"prehistoric":
			obstacles = PrehistoricSet.build(self, zones, Callable(self, "ground_y"))
	_scatter_decor()
	var zi := 0
	for zid: String in zones:
		zi += 1
		PhProps.clutter_around(self, era_id, zones[zid], Callable(self, "ground_y"), 100 + zi, 7)
	_actor_root = Node3D.new()
	add_child(_actor_root)
	player = Actor3D.new()
	# The investigator: a travelling cloak, satchel and field notebook that read as a DETECTIVE in every era. No modern suit.
	player.setup(Looks3D.LOOKS["detective"])
	add_child(player)
	cam = Camera3D.new()
	cam.fov = 50.0  # V13.1: was 58; hero range 45-55, characters ~16% larger at the arrival camera
	cam.far = 600.0
	add_child(cam)
	cam.current = true
	var start: String = GameState.location if zones.has(GameState.location) else str(zones.keys()[0])
	_pos = zones[start] + Vector3(2.5, 0, 4.0)
	_pos.y = ground_y(_pos.x, _pos.z)
	_current_zone = start
	if era_id == "pharaonic":
		_pitch = 0.17   # lower boom: the arrival view takes in the pyramid, not only sand
	elif era_id == "fatimid":
		_pitch = 0.2    # the house fronts and skyline, not only paving
	if OS.get_environment("ZAMAN_DEBUG_POS") != "":  # dev/QA only
		var parts := OS.get_environment("ZAMAN_DEBUG_POS").split(",")
		_pos = Vector3(float(parts[0]), 0, float(parts[1]))
		_pos.y = ground_y(_pos.x, _pos.z)
		if parts.size() > 2:
			_yaw = float(parts[2])
	if OS.get_environment("ZAMAN_DEBUG_CAM") != "":  # dev/QA only: 'dist,pitch' close-up shots
		var cp := OS.get_environment("ZAMAN_DEBUG_CAM").split(",")
		_dist = float(cp[0])
		if cp.size() > 1:
			_pitch = float(cp[1])
	_update_camera(1.0)
	var znames := {}
	for zid: String in zones:
		znames[zid] = GameState.world_map.name_ar(zid)
	_nav = NavOverlay.make(zones, znames, era_id)
	_nav.fast_travel_requested.connect(func() -> void: fast_travel_requested.emit())
	add_child(_nav)
	player.position = _pos
	walk = WalkGrid.new(obstacles, Rect2(-WORLD_W * 0.5 - 8.0, -WORLD_D * 0.5 - 10.0, WORLD_W + 18.0, WORLD_D * 0.5 + 54.0),
		Vector2(_pos.x, _pos.z))
	place_actors()
	if OS.get_environment("ZAMAN_NO_MERGE") == "":
		_merge_static_primitives()
	_cull_small(self)
	var fires: Array = []
	for n: Node in get_tree().get_nodes_in_group("flicker"):
		if is_ancestor_of(n):
			fires.append(n)
	look.populate(zones, Callable(self, "ground_y"), fires)
	apply_level(look.level, false)
	_auto_quality = not OS.has_environment("ZAMAN_DEBUG_LOW") and not OS.has_feature("movie")
	var slot_name: String = GameState.world_map.slot_name(GameState.slot_index)
	if OS.get_environment("ZAMAN_DEBUG_SLOT") != "":  # dev/QA only
		slot_name = OS.get_environment("ZAMAN_DEBUG_SLOT")
	set_slot(slot_name)
	if OS.get_environment("ZAMAN_DEBUG_TOD") != "":  # dev/QA only: force a time of day (0..1)
		_tod_lock = true
		_apply_tod(fposmod(float(OS.get_environment("ZAMAN_DEBUG_TOD")), 1.0))
	elif GameState.clock != null:
		set_time_of_day(GameState.clock.time_of_day())
	if OS.has_feature("web") or OS.get_environment("ZAMAN_WARM_SHADERS") != "":
		_warm_shaders()  # not awaited: it hides the era now and shows it back over the next frames
	if OS.get_environment("ZAMAN_DEBUG_STATS") != "":  # dev/QA only: render-load snapshot for the FPS gate
		await get_tree().create_timer(3.0).timeout
		print("[STATS] era=", era_id, " draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " video_mem=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))


## Web fix (9 Dec): the first frame of an era used to draw every mesh at once, and WebGL compiles a shader
## program on its first draw (about 100 programs per era, each a blocking link through ANGLE), so Chrome saw
## one task of more than a minute and flagged the page unresponsive. Here every mesh starts hidden from the
## camera (render layers, so gameplay visibility is untouched) and comes back in batches, one batch per
## frame, behind a loading card. Culling is lifted for the batch's first frame so meshes outside the view
## compile too. The batch grows while frames stay short and shrinks when a frame gets long.
func _warm_shaders() -> void:
	var todo: Array[GeometryInstance3D] = []
	_collect_drawables(self, todo)
	if todo.is_empty():
		return
	if OS.has_feature("web"):
		for g: GeometryInstance3D in todo:
			_lite_materials_of(g)
	var saved_layers: Dictionary = {}
	for g: GeometryInstance3D in todo:
		saved_layers[g] = g.layers
		g.layers = 0
	_warming = true
	var card := ScreenFX.loading_card(self)
	var label: Label = card.get_child(0).get_child(0) as Label
	var base_text := label.text
	var seen: Dictionary = {}
	var keys: Dictionary = {}   # material -> shader key (cached)
	var batch := 1   # new shaders per frame
	var i := 0
	while i < todo.size():
		if not is_inside_tree():
			return
		var t0 := Time.get_ticks_msec()
		var shown: Array = []   # [node, visibility_range_end, extra_cull_margin]
		var fresh := 0
		while i < todo.size() and fresh < batch:
			var g: GeometryInstance3D = todo[i]
			i += 1
			if not is_instance_valid(g):
				continue
			for m in _materials_of(g):
				if not keys.has(m):
					keys[m] = _shader_key(m)
				if not seen.has(keys[m]):
					seen[keys[m]] = true
					fresh += 1
			shown.append([g, g.visibility_range_end, g.extra_cull_margin])
			g.layers = saved_layers[g]
			g.visibility_range_end = 0.0
			g.extra_cull_margin = 16384.0
		label.text = "%s  %d%%" % [base_text, int(100.0 * i / todo.size())]
		await RenderingServer.frame_post_draw
		for e: Array in shown:
			var g: GeometryInstance3D = e[0]
			if is_instance_valid(g):
				g.visibility_range_end = e[1]
				g.extra_cull_margin = e[2]
		var ms := Time.get_ticks_msec() - t0
		if ms < 300:
			batch = mini(batch * 2, 16)
		elif ms > 1000:
			batch = 1
	_warming = false
	if is_instance_valid(card):
		card.queue_free()


func _collect_drawables(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).layers != 0:
		out.append(n as GeometryInstance3D)
	for ch in n.get_children():
		_collect_drawables(ch, out)


## Materials that would compile to the same shader share a key, so a batch counts real compiles: the
## shader of a BaseMaterial3D follows its modes, flags and which texture slots are filled.
static func _shader_key(m: Variant) -> String:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return "S%d" % (sh.get_instance_id() if sh != null else 0)
	if m is BaseMaterial3D:
		var parts := PackedStringArray([(m as Object).get_class()])
		for prop: Dictionary in (m as Object).get_property_list():
			if int(prop["usage"]) & PROPERTY_USAGE_STORAGE == 0:
				continue
			var v: Variant = (m as Object).get(str(prop["name"]))
			match typeof(v):
				TYPE_BOOL, TYPE_INT:
					parts.append(str(v))
				TYPE_OBJECT:
					parts.append("1" if v != null else "0")
		return ",".join(parts)
	return str(m)


## Browser: a lit material with a normal map cost about 15 s of blocking WebGL compiles per shader on an
## Intel laptop GPU (six program variants, the lit ones near 2.5 s each), against a fraction of a second
## without. The browser build drops the costly extras; the desktop build keeps them.
static func _lite_materials_of(g: GeometryInstance3D) -> void:
	for m in _materials_of(g):
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			b.normal_enabled = false
			b.heightmap_enabled = false
			b.clearcoat_enabled = false
			b.anisotropy_enabled = false
			b.rim_enabled = false
			b.subsurf_scatter_enabled = false
			b.backlight_enabled = false


static func _materials_of(g: GeometryInstance3D) -> Array:
	var out: Array = []
	if g.material_override != null:
		out.append(g.material_override)
	if g.material_overlay != null:
		out.append(g.material_overlay)
	if out.is_empty() and g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m != null:
					out.append(m)
	elif out.is_empty() and g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			for s in mm.mesh.get_surface_count():
				var m := mm.mesh.surface_get_material(s)
				if m != null:
					out.append(m)
	if out.is_empty():
		out.append(g.get_class())
	return out


## FPS gate work: collapse every static primitive that shares a cached Builder3D flat material
## into one world-space ArrayMesh per material. Thousands of small draws become a few dozen.
## Skips actors, markers (spin/pulse/flicker), textured (pbr) parts and unique materials.
func _merge_static_primitives() -> void:
	var by_mat: Dictionary = {}
	_collect_mergeable(self, by_mat)
	var merged := 0
	for m: StandardMaterial3D in by_mat:
		var list: Array = by_mat[m]
		if list.size() < 4:
			continue
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var idxs := PackedInt32Array()
		for mi: MeshInstance3D in list:
			var t: Transform3D = global_transform.affine_inverse() * mi.global_transform
			for si in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var nn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var ii: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var base := verts.size()
				for j in v.size():
					verts.append(t * v[j])
					norms.append((t.basis * nn[j]).normalized())
				if ii.is_empty():
					for j in v.size():
						idxs.append(base + j)
				else:
					for j in ii:
						idxs.append(base + j)
		var am := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_INDEX] = idxs
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var big := MeshInstance3D.new()
		big.mesh = am
		big.material_override = m
		add_child(big)
		for mi: MeshInstance3D in list:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
		merged += list.size()
	if OS.get_environment("ZAMAN_DEBUG_STATS") != "":
		print("[MERGE] era=", era_id, " merged_meshes=", merged, " materials=", by_mat.size())


func _collect_mergeable(n: Node, out: Dictionary) -> void:
	if n == _actor_root or (player != null and n == player):
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mo: Material = mi.material_override
		if mo is StandardMaterial3D and mi.mesh != null and not mi.is_in_group("spin") and not mi.is_in_group("pulse") and not mi.is_in_group("flicker"):
			if out.has(mo):
				out[mo].append(mi)
			else:
				out[mo] = [mi]
	for ch in n.get_children():
		_collect_mergeable(ch, out)


func _layout_zones() -> void:
	for id: String in GameState.world_map.order:
		var mp: Array = GameState.world_map.location(id).get("map_pos", [0.5, 0.5])
		var x := (float(mp[0]) - 0.45) * WORLD_W
		var z := (float(mp[1]) - 0.6) * WORLD_D
		zones[id] = Vector3(x, 0, z)


## Terrain height. Flat around every place, soft dunes between, a bank falling into the river.
func ground_y(x: float, z: float) -> float:
	var near := 999.0
	for c: Vector3 in zones.values():
		near = minf(near, Vector2(x - c.x, z - c.z).length())
	var open := smoothstep(15.0, 30.0, near)
	var h := _noise.get_noise_2d(x, z) * 3.6 * open
	if era_id == "fatimid":
		h = 0.0   # a built city stands on level ground
	if z > 41.0:
		h = lerpf(h, -1.4, clampf((z - 41.0) / 5.0, 0.0, 1.0))
	return h


func _make_environment() -> void:
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	add_child(sun)
	look = EraLook.new()
	add_child(look)
	if OS.has_environment("ZAMAN_DEBUG_LOW"):  # dev/QA only: screenshot the F10 profile
		look.level = EraLook.LOW
	else:
		quality.load_saved()
		# Web fix (9 Dec): the browser starts on the light level (Chrome flagged the page unresponsive on
		# weaker machines); a level the player picked in Settings or with F10 is kept.
		if OS.has_feature("web"):
			look.level = mini(quality.level, EraLook.WEB) if quality.by_user else EraLook.LOW
		else:
			look.level = quality.level
	look.setup(era_id, env, sun)


func _make_terrain() -> void:
	var step := 2.0
	var x0 := -WORLD_W * 0.5 - 20.0
	var z0 := -WORLD_D * 0.5 - 25.0
	var nx := int((WORLD_W + 90.0) / step)
	var nz := int((WORLD_D + 60.0) / step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paths: Array = _path_segments()
	for i in nx:
		for j in nz:
			var p: Array = []
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var x := x0 + (i + d.x) * step
				var z := z0 + (j + d.y) * step
				p.append(Vector3(x, ground_y(x, z), z))
			for tri: Array in [[0, 1, 2], [1, 3, 2]]:
				var cx := 0.0
				var cz := 0.0
				for k: int in tri:
					cx += (p[k] as Vector3).x / 3.0
					cz += (p[k] as Vector3).z / 3.0
				var col := _ground_color(cx, cz, paths)
				for k: int in tri:
					st.set_color(col)
					st.add_vertex(p[k])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	_apply_ground_detail(m)
	mi.material_override = m
	add_child(mi)
	# river
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 200)
	water.mesh = pm
	# ripple normal: procedural waves catch the sun instead of a flat blue sheet
	var waves := FastNoiseLite.new()
	waves.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	waves.frequency = 0.35
	waves.fractal_octaves = 3
	var wn := NoiseTexture2D.new()
	wn.noise = waves
	wn.width = 512
	wn.height = 512
	wn.seamless = true
	wn.as_normal_map = true
	wn.bump_strength = 4.0
	water.material_override = EraLook.water_material(era_id, wn)
	water.position = Vector3(0, WATER_Y, 41.0 + 100.0)
	add_child(water)


## Fine grain on the terrain: a tiling noise texture, projected from above
## (triplanar, so no UVs are needed), multiplies the vertex colours, and a
## matching normal map catches the sun. Two scales avoid visible repetition.
func _apply_ground_detail(m: StandardMaterial3D) -> void:
	var fine := FastNoiseLite.new()
	fine.noise_type = FastNoiseLite.TYPE_CELLULAR
	fine.frequency = 0.045
	fine.seed = 7
	var tex := NoiseTexture2D.new()
	tex.noise = fine
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.72, 0.70, 0.66), Color(1.12, 1.1, 1.05)])
	tex.color_ramp = ramp
	m.albedo_texture = load(_ground_set("Color"))  # ambientCG, CC0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.12, 0.12, 0.12)
	var grain := FastNoiseLite.new()
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain.frequency = 0.08
	var nt := NoiseTexture2D.new()
	nt.noise = grain
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	m.normal_enabled = true
	m.normal_texture = load(_ground_set("NormalGL"))
	m.roughness_texture = load(_ground_set("Roughness"))
	m.normal_scale = 0.55 if era_id == "prehistoric" else 1.0


## Terrain PBR set per era (ambientCG, CC0): sand, stone paving, dry earth.
func _ground_set(kind: String) -> String:
	var id := "Ground097"
	match era_id:
		"fatimid", "prehistoric":
			id = "Ground080"    # dry earth; the grass is real tufts on top (PrehistoricSet)
	return "res://assets/3d/pbr/%s/%s_1K-JPG_%s.jpg" % [id, id, kind]


func _path_segments() -> Array:
	var segs: Array = []
	var hub: Vector3 = zones.get("workers_fire", zones.values()[0])
	for id: String in zones:
		if zones[id] != hub:
			segs.append([Vector2(hub.x, hub.z), Vector2((zones[id] as Vector3).x, (zones[id] as Vector3).z)])
	return segs


func _ground_color(x: float, z: float, paths: Array) -> Color:
	var n := _noise.get_noise_2d(x * 3.1, z * 3.1) * 0.5 + 0.5
	var col := Color("cbbb98").lerp(Color("a99877"), n * 0.7)
	col = col.lerp(Color("ded2b2"),clampf(_noise.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * 0.5 + 0.1, 0.0, 0.35))
	var scrub := clampf(_noise.get_noise_2d(x * 0.9 + 90.0, z * 0.9 - 30.0) * 1.6 - 0.25, 0.0, 1.0)
	col = col.lerp(Color("a9a35a"), scrub * 0.55)      # dry scrub patches
	var rocky := clampf(_noise.get_noise_2d(x * 1.4 - 70.0, z * 1.4 + 55.0) * 1.8 - 0.55, 0.0, 1.0)
	col = col.lerp(Color("9a8466"), rocky * 0.6)       # stony ground
	var dmin := 999.0
	for s: Array in paths:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var p := Vector2(x, z)
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		dmin = minf(dmin, p.distance_to(a + (b - a) * t))
	var on_path := (1.0 - smoothstep(1.5, 3.4, dmin)) * 0.75
	if era_id == "fatimid":
		# city streets: packed pale earth; the flagstones are real patches (FatimidSet)
		col = Color("c9ad84").lerp(Color("a88e6a"), n * 0.7)
		col = col.lerp(Color("8f785a"), on_path * 0.6)
	elif era_id == "prehistoric":
		# green Nile-edge savanna: grass and damp earth dominate, bare sand only on paths
		col = Color("8ea052").lerp(Color("5e7c38"), n * 0.9)
		var meadow := clampf(_noise.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * 0.5 + 0.5, 0.0, 1.0)
		col = col.lerp(Color("a8a65a"), meadow * 0.45)
		col = col.lerp(Color("c4a780"), rocky * 0.6)      # stony brown outcrops
		var trodden := 999.0
		for c: Vector3 in zones.values():
			trodden = minf(trodden, Vector2(x - c.x, z - c.z).length())
		col = col.lerp(Color("c8a67c"), maxf(on_path, 1.0 - smoothstep(3.0, 10.0, trodden + n * 4.0)))   # worn earth
	else:
		# V13.1: the sand texture (Ground097) is already warm; a warm tint on top made one orange
		# wash (screen sand was RGB 180,120,78). Neutral, slightly cool tints keep the grain and
		# give pale limestone chips and darker gravel so the ground has value structure.
		col = Color("d9d6cf").lerp(Color("b4aea4"), n * 0.8)
		col = col.lerp(Color("eeece6"), clampf(_noise.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * 0.5 + 0.1, 0.0, 0.4))
		col = col.lerp(Color("aaa48c"), scrub * 0.45)      # dry scrub
		col = col.lerp(Color("8e8780"), rocky * 0.6)       # grey gravel
		col = col.lerp(Color("a89a86"), on_path)           # trodden path
	if z > 36.0:   # river bank: damp earth and green
		col = col.lerp(Color("6f8a45"), clampf((z - 36.0) / 6.0, 0.0, 0.8))
	return col


func _scatter_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var made := 0
	var tries := 0
	var target := 60 if era_id == "prehistoric" else 34
	while made < target and tries < 1100:
		tries += 1
		var x := rng.randf_range(-WORLD_W * 0.55, WORLD_W * 0.5)
		var z := rng.randf_range(-WORLD_D * 0.55, 36.0)
		var near := 999.0
		for c: Vector3 in zones.values():
			near = minf(near, Vector2(x - c.x, z - c.z).length())
		if near < 18.0 or x > 40.0 and absf(z) < 50.0 and x > zones.get("pyramid_ramp", Vector3.ZERO).x - 4.0:
			continue
		if _inside_solid(x, z, 1.0):
			continue
		var y := ground_y(x, z)
		var r := rng.randf()
		if era_id == "prehistoric":
			# dense Nile-edge growth: leafy trees and bushes, some boulders, few palms
			if r < 0.4:
				PreProps.place(self, "acacia_a" if made % 2 == 0 else "acacia_b", Vector3(x, y, z), made * 71.0, rng.randf_range(1.0, 1.6))
			elif r < 0.75:
				PreProps.place(self, "shrub", Vector3(x, y, z), made * 37.0, rng.randf_range(0.9, 1.9))
			elif r < 0.9:
				PreProps.place(self, "rock_%d" % (made % 3), Vector3(x, y, z), made * 53.0, rng.randf_range(0.8, 2.4))
			else:
				Builder3D.palm(self, Vector3(x, y, z), rng.randf_range(0.9, 1.3), made)
		elif era_id == "fatimid":
			# a lived-in city: planted palms in pits, no wild rocks
			if r < 0.6:
				Builder3D.palm(self, Vector3(x, y, z), rng.randf_range(0.8, 1.1), made)
			else:
				Builder3D.bush(self, Vector3(x, y, z), rng.randf_range(0.7, 1.1), made)
		elif r < 0.55:
			PhProps.file_model(self, "trees/date_palm_mature", Vector3(x, y, z), rng.randf_range(0.7, 1.1), made * 1.3)
		else:
			PhProps.boulder(self, Vector3(x, y, z), rng.randf_range(1.4, 3.2), rng)
		made += 1
	_place_animals()
	_place_pickups()
	_place_world_changes()


## Echoes of earlier eras made visible IN 3D: world_changes entries whose `when` flag is
## active appear as a colored relic prop or a readable wooden sign at their location.
## (Same data as the 2D view; realm3d renders it here so the butterfly effect shows in 3D too.)
func _place_world_changes() -> void:
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	var flags := WorldChanges.current_flags()
	for loc_id: String in zones:
		for c: Dictionary in WorldChanges.active(d, loc_id, flags):
			var cells: Array = c.get("cell", [5, 5])
			var pos := _cell_pos(loc_id, Vector2i(int(cells[0]), int(cells[1])))
			if str(c.get("kind", "prop")) == "sign":
				var post := Node3D.new()
				post.position = pos
				add_child(post)
				Builder3D.cyl(post, 0.05, 0.06, 1.1, Vector3(0, 0.55, 0), Color("6b4a2b"), 6)
				Builder3D.box(post, Vector3(1.4, 0.8, 0.06), Vector3(0, 1.35, 0), Color("8a6a42"))
				var l := Label3D.new()
				l.text = "◈ " + str(c.get("text", ""))
				l.font = preload("res://assets/fonts/Cairo.ttf")
				l.font_size = 26
				l.pixel_size = 0.006
				l.width = 210.0  # wrap onto the board instead of one long floating line
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.outline_size = 8
				l.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
				l.modulate = Color("ffe9a8")
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.position = Vector3(0, 1.36, 0.05)  # on the board face, not floating above it
				post.add_child(l)
			else:
				var relic := Node3D.new()
				relic.position = pos + Vector3(0.85, 0.0, 0.45)  # off the sign's cell so both read
				add_child(relic)
				var col := Color(str(c.get("color", "d9a441")))
				Builder3D.cyl(relic, 0.3, 0.38, 0.5, Vector3(0, 0.25, 0), col, 8)
				Builder3D.box(relic, Vector3(0.4, 0.3, 0.4), Vector3(0, 0.62, 0), col.lightened(0.2)).add_to_group("spin")


func _inside_solid(x: float, z: float, margin: float) -> bool:
	for o: Array in obstacles:
		if Vector2(x, z).distance_to(o[0]) < float(o[1]) + margin:
			return true
	return false


## Ground collectibles: coins to spend with traders and glowing relic shards worth a few coins.
## Scattered off the beaten path so exploring the world pays; pickup is walk-over.
func _place_pickups() -> void:
	for p: Dictionary in _pickups:
		(p["node"] as Node).queue_free()
	_pickups.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23 + int(abs(hash(era_id)))
	var placed := 0
	var tries := 0
	while placed < 7 and tries < 400:
		tries += 1
		var x := rng.randf_range(-WORLD_W * 0.5, WORLD_W * 0.5)
		var z := rng.randf_range(-WORLD_D * 0.5, 30.0)
		var near := 999.0
		for c: Vector3 in zones.values():
			near = minf(near, Vector2(x - c.x, z - c.z).length())
		if near < 9.0 or _inside_solid(x, z, 0.8):
			continue
		var n := Node3D.new()
		var relic := placed == 6
		if relic:
			var shard := Builder3D.box(n, Vector3(0.22, 0.34, 0.1), Vector3(0, 0.55, 0), Color("8ad0ff"))
			shard.rotation.z = 0.5
			shard.add_to_group("spin")
		else:
			Builder3D.cyl(n, 0.16, 0.16, 0.05, Vector3(0, 0.35, 0), Color("ffd45a"), 12, Vector3(90, 0, 0), 1.2).add_to_group("spin")
		n.position = Vector3(x, ground_y(x, z), z)
		add_child(n)
		_pickups.append({"node": n, "kind": "relic" if relic else "coin", "id": ""})
		placed += 1
	# Ground papers: data-driven lore pickups tied to the era's cases and chained arcs
	# (the scenario web: deeds, the qadi's diary, nomination lists). Read once per session.
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	for paper: Dictionary in d.get("papers", []):
		var pid := str(paper.get("id", ""))
		if pid == "" or _papers_seen.get(pid, false):
			continue
		var zp: Vector3 = zones.get(str(paper.get("zone", "")), Vector3.ZERO)
		var px := zp.x + float(paper.get("dx", 0.0))
		var pz := zp.z + float(paper.get("dz", 0.0))
		var pn := Node3D.new()
		var sheet := Color("e8dcc0")          # papyrus / linen paper
		if era_id == "prehistoric":
			sheet = Color("d8c8a0")            # no writing in 7000 BC: marked bone instead
		Builder3D.box(pn, Vector3(0.34, 0.03, 0.46), Vector3(0, 0.42, 0), sheet, Vector3(0, 25, 8)).add_to_group("spin")
		Builder3D.cyl(pn, 0.05, 0.05, 0.40, Vector3(-0.14, 0.42, 0), Color("c9b489"), 8, Vector3(90, 0, 25)).add_to_group("spin")
		pn.position = Vector3(px, ground_y(px, pz), pz)
		add_child(pn)
		_pickups.append({"node": pn, "kind": "paper", "id": pid})
	# Flashback triggers (scenario web): invisible radius zones; walking in fires a memory.
	_flash_zones.clear()
	for fb: Dictionary in d.get("flashbacks", []):
		var fid := str(fb.get("id", ""))
		if fid == "" or _flash_seen.get(fid, false):
			continue
		var fz: Vector3 = zones.get(str(fb.get("zone", "")), Vector3.ZERO)
		_flash_zones.append({"id": fid, "pos": fz + Vector3(float(fb.get("dx", 0.0)), 0, float(fb.get("dz", 0.0))), "r": float(fb.get("radius", 3.5))})


func _check_flashbacks() -> void:
	if frozen:
		return
	for i in range(_flash_zones.size() - 1, -1, -1):
		var f: Dictionary = _flash_zones[i]
		if Vector2(_pos.x - (f["pos"] as Vector3).x, _pos.z - (f["pos"] as Vector3).z).length() < float(f["r"]):
			_flash_seen[str(f["id"])] = true
			_flash_zones.remove_at(i)
			flashback.emit(str(f["id"]))


func _check_pickups() -> void:
	if frozen or _pickups.is_empty():
		return
	for i in range(_pickups.size() - 1, -1, -1):
		var p: Dictionary = _pickups[i]
		var pn := p["node"] as Node3D
		if pn == null:
			_pickups.remove_at(i)
			continue
		if Vector2(_pos.x - pn.position.x, _pos.z - pn.position.z).length() < 1.3:
			collected.emit(str(p["kind"]), str(p["id"]))
			pn.queue_free()
			_pickups.remove_at(i)


## Working and herd animals of the era (Quaternius CC0 pack). Donkeys hauled loads in
## pharaonic Egypt and crowded medieval Cairo markets; cattle grazed the Nile edge.
func _place_animals() -> void:
	if era_id == "prehistoric":
		# no donkeys here: donkey domestication in Egypt is 4th millennium BC, this camp is ~7000 BC.
		# wild cattle (aurochs-type) grazed the Nile edge, so only bulls roam this era.
		Builder3D.animal(self, Vector3(-10.0, ground_y(-10.0, 9.0), 9.0), BULL_GLB, -1.1, 1.7)
		Builder3D.animal(self, Vector3(-13.0, ground_y(-13.0, 6.0), 6.0), BULL_GLB, 2.2, 1.4)
	elif era_id == "pharaonic":
		var ramp: Vector3 = zones.get("pyramid_ramp", Vector3(24, 0, 0))
		Builder3D.animal(self, Vector3(ramp.x - 8.0, ground_y(ramp.x - 8.0, ramp.z + 4.0), ramp.z + 4.0), DONKEY_GLB, 2.4, 1.6, DONKEY_TINT)
	elif era_id == "fatimid":
		var market: Vector3 = zones.get("spice_market", Vector3(-18, 0, 6))
		Builder3D.animal(self, Vector3(market.x + 12.5, ground_y(market.x + 12.5, market.z - 8.0), market.z - 8.0), DONKEY_GLB, -0.8, 1.5, DONKEY_TINT)


## Place NPCs by the clock slot and objects by their place. Rebuilt when the case or the slot changes.
func rebuild_actors() -> Array[String]:
	# People the player could see before the clock moved them on: if they leave, say where they
	# went (era_scene toasts it), so nobody just vanishes in front of the player.
	var seen: Dictionary = {}
	for id: String in actors:
		var a0 := actors[id] as Actor3D
		if is_instance_valid(a0) and Vector2(_pos.x - a0.position.x, _pos.z - a0.position.z).length() < 16.0:
			seen[id] = true
	place_actors()
	if OS.has_feature("web"):
		var people: Array[GeometryInstance3D] = []
		_collect_drawables(_actor_root, people)
		for g: GeometryInstance3D in people:
			_lite_materials_of(g)
	var left: Array[String] = []
	var wm: WorldMap = GameState.world_map
	for npc: Dictionary in GameState.engine.case_data.get("npcs", []):
		var id: String = npc["id"]
		if not seen.has(id):
			continue
		var a1 := actors.get(id) as Actor3D
		if a1 == null or Vector2(_pos.x - a1.position.x, _pos.z - a1.position.z).length() >= 16.0:
			var loc := wm.npc_location(id, GameState.slot_index)
			left.append("%s راح %s" % [str(npc.get("name", id)), wm.name_ar(loc) if loc != "" else "مكان تاني"])
	return left


func place_actors() -> void:
	for n: Node in _actor_root.get_children():
		n.queue_free()
	actors.clear()
	_wander.clear()
	points.clear()
	var wm: WorldMap = GameState.world_map
	for npc: Dictionary in GameState.engine.case_data.get("npcs", []):
		var id: String = npc["id"]
		var loc := wm.npc_location(id, GameState.slot_index)
		if loc == "" or not zones.has(loc):
			continue
		var cell := wm.npc_cell(loc, id)
		var pos := _cell_pos(loc, cell)
		var a := Actor3D.new()
		a.setup(_looks.get(id, {}), str(npc.get("name", id)))
		_actor_root.add_child(a)
		a.watch = player
		a.position = pos
		a.face_to(zones[loc] + Vector3(0, 0, 0))
		a.play("Idle_Talking" if int(hash(id)) % 2 == 0 else "Idle")
		actors[id] = a
		_base_yaw[id] = a.rotation.y
		var wrng := RandomNumberGenerator.new()
		wrng.seed = int(abs(hash(id))) + 7
		_wander[id] = {"home": pos, "zone": loc, "role": _role_for(loc), "target": pos, "wait": wrng.randf_range(1.0, 6.0), "walking": false, "mode": "idle", "work_t": 0.0, "rng": wrng}
		points.append({"kind": "npc", "id": id, "name": str(npc.get("name", id)), "pos": pos, "node": a})
	for o: Dictionary in GameState.engine.objects:
		var oid: String = o["id"]
		var loc := wm.object_location(oid)
		if loc == "" or not zones.has(loc):
			continue
		var cell: Array = wm.location(loc).get("object_cells", {}).get(oid, [5, 5])
		var pos := _cell_pos(loc, Vector2i(int(cell[0]), int(cell[1])))
		var m := _make_marker(str(o.get("name_ar", oid)))
		_actor_root.add_child(m)
		m.position = pos
		points.append({"kind": "object", "id": oid, "name": str(o.get("name_ar", oid)), "pos": pos, "node": m})
	_place_case_sign()
	_update_focus(true)


## V19: a notice board near the start opens the era's case board (the 6 extra cases were hidden
## behind the B key with nothing in the world pointing at them).
func _place_case_sign() -> void:
	var start := str(GameState.world_map.start)
	if not zones.has(start):
		return
	var pos := _cell_pos(start, Vector2i(10, 4))   # ahead-right of the spawn, never between camera and player
	var post := Node3D.new()
	post.position = pos
	_actor_root.add_child(post)
	var face := _cell_pos(start, Vector2i(5, 9)) - pos   # turn the notes toward where the player starts
	post.rotation.y = atan2(face.x, face.z)
	Builder3D.cyl(post, 0.06, 0.07, 1.3, Vector3(-0.55, 0.65, 0), Color("5a3d22"), 6)
	Builder3D.cyl(post, 0.06, 0.07, 1.3, Vector3(0.55, 0.65, 0), Color("5a3d22"), 6)
	Builder3D.box(post, Vector3(1.5, 0.9, 0.07), Vector3(0, 1.4, 0), Color("8a6a42"))
	for i in 3:   # pinned notes
		Builder3D.box(post, Vector3(0.32, 0.4, 0.02), Vector3(-0.45 + i * 0.45, 1.4, 0.05), Color("e8dcc0"))
	var l := Label3D.new()
	l.text = "لوحة القضايا"
	l.font = preload("res://assets/fonts/Cairo.ttf")
	l.font_size = 28
	l.pixel_size = 0.006
	l.outline_size = 8
	l.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
	l.modulate = Color("ffe9a8")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.05, 0)
	post.add_child(l)
	points.append({"kind": "board", "id": "case_board", "name": "لوحة القضايا", "pos": pos, "node": post})


func _cell_pos(loc: String, cell: Vector2i) -> Vector3:
	var c: Vector3 = zones[loc]
	var x := c.x + (float(cell.x) - 5.5) * CELL_M
	var z := c.z + (float(cell.y) - 5.5) * CELL_M
	for o: Array in obstacles:   # keep people and clues out of walls and props
		var d := Vector2(x, z) - (o[0] as Vector2)
		var r: float = float(o[1]) + 0.9
		if d.length() < r:
			var dir := d.normalized() if d.length() > 0.01 else Vector2.RIGHT
			x = (o[0] as Vector2).x + dir.x * r
			z = (o[0] as Vector2).y + dir.y * r
	if walk != null:  # never behind a wall the player cannot pass
		var q := walk.reachable(Vector2(x, z), 1.6)
		x = q.x
		z = q.y
	return Vector3(x, ground_y(x, z), z)


func _make_marker(label_text: String) -> Node3D:
	var n := Node3D.new()
	var gem := Builder3D.cyl(n, 0.0, 0.11, 0.17, Vector3(0, 0.82, 0), Color("ffd45a"), 4, Vector3.ZERO, 1.6)
	Builder3D.cyl(n, 0.11, 0.0, 0.17, Vector3(0, 0.65, 0), Color("ffd45a"), 4, Vector3.ZERO, 1.6)
	gem.add_to_group("spin")
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.48
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1.0, 0.84, 0.4, 0.55)
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = rm
	ring.position = Vector3(0, 0.05, 0)
	ring.add_to_group("pulse")
	n.add_child(ring)
	var l := OmniLight3D.new()
	l.light_color = Color("ffd070")
	l.light_energy = 0.3
	l.omni_range = 2.2
	l.position = Vector3(0, 0.9, 0)
	n.add_child(l)
	return n


func set_slot(slot: String) -> void:
	# Legacy entry point: a named slot is just a fixed hour on the 24h cycle.
	var hours := {"dawn": 6.2, "morning": 9.0, "noon": 12.0, "afternoon": 14.5, "dusk": 17.4}
	_tod_lock = false
	set_time_of_day(float(hours.get(slot, 9.0)) / 24.0)


## 0 by day, 1 by night; smooth ramps around sunrise (5.5-7.5) and sunset (17.5-19.5).
static func _night_factor(h: float) -> float:
	if h >= 7.5 and h <= 17.5:
		return 0.0
	if h >= 19.5 or h <= 5.5:
		return 1.0
	if h > 17.5:
		return (h - 17.5) / 2.0
	return 1.0 - (h - 5.5) / 2.0


## Drive the whole sky from the in-game clock: t is 0..1 of a 24h day (0 = midnight).
## Called by era_scene whenever the clock moves; the sun, sky, fog and fire glow follow by themselves.
func set_time_of_day(t: float) -> void:
	if _tod_lock:
		return
	_apply_tod(fposmod(t, 1.0))


func _apply_tod(t: float) -> void:
	var h := t * 24.0
	var i := 0
	while i < TOD_KEYS.size() - 2 and h > TOD_KEYS[i + 1]:
		i += 1
	var a: Array = TOD[i]
	var b: Array = TOD[i + 1]
	var f := clampf((h - TOD_KEYS[i]) / (TOD_KEYS[i + 1] - TOD_KEYS[i]), 0.0, 1.0)
	_night = _night_factor(h)
	look.apply_time(lerpf(a[0], b[0], f), lerpf(a[1], b[1], f), (a[2] as Color).lerp(b[2], f),
		lerpf(a[3], b[3], f), lerpf(a[4], b[4], f), (a[5] as Color).lerp(b[5], f),
		(a[6] as Color).lerp(b[6], f), (a[7] as Color).lerp(b[7], f), _night)


## Extra input actions for sprint, camera stick and the quality toggle, made in code so the project
## input map stays untouched. Keyboard and gamepad both work.
static func ensure_actions() -> void:
	var defs := {
		"sprint": [_key(KEY_SHIFT), _pad_button(JOY_BUTTON_LEFT_SHOULDER), _pad_button(JOY_BUTTON_LEFT_STICK)],
		"cam_left": [_pad_axis(JOY_AXIS_RIGHT_X, -1.0)],
		"cam_right": [_pad_axis(JOY_AXIS_RIGHT_X, 1.0)],
		"cam_up": [_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)],
		"cam_down": [_pad_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"quality_toggle": [_key(KEY_F10)],
		"fps_toggle": [_key(KEY_F3)],
	}
	for a: String in defs:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.25)
		for ev: InputEvent in defs[a]:
			InputMap.action_add_event(a, ev)


static func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


static func _pad_button(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


static func _pad_axis(axis: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


## F3: small FPS counter for performance checks (top-left, hidden by default).
var _fps_acc := 0.0
var _fps_label_ref: Label = null


func _fps_label() -> Label:
	if _fps_label_ref == null:
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		_fps_label_ref = Label.new()
		_fps_label_ref.position = Vector2(8, 132)   # clear of the compact case card (bottom edge ~123)
		_fps_label_ref.add_theme_font_size_override("font_size", 16)
		_fps_label_ref.add_theme_color_override("font_color", Color("ffe9a8"))
		_fps_label_ref.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		_fps_label_ref.add_theme_constant_override("shadow_offset_x", 2)
		_fps_label_ref.add_theme_constant_override("shadow_offset_y", 2)
		_fps_label_ref.visible = OS.get_environment("ZAMAN_DEBUG_FPS") != ""  # dev/QA: force-show for shots
		layer.add_child(_fps_label_ref)
	return _fps_label_ref


func apply_level(l: int, remember: bool) -> void:
	quality_high = l != EraLook.LOW
	look.set_level(l)
	get_tree().call_group(PrehistoricSet.COVER_GROUP, "set_visible", quality_high)
	if remember:
		quality.level = l
		quality.save()


## F10: cycle high / balanced / light. The choice is remembered and the auto pick stops.
func toggle_quality() -> void:
	var l := quality.cycle(EraLook.WEB if OS.has_feature("web") else EraLook.HIGH)
	apply_level(l, false)
	_notice("الرسوميات: %s (F10)" % ["خفيفة", "متوازنة", "عالية"][l])


func _process(delta: float) -> void:
	if not _auto_quality or frozen or _warming or look == null or not get_window().has_focus():
		return
	if quality.tick(delta):
		if quality.wants_2d:
			_auto_quality = false
			# V24 (owner: "no 2D at all"): too slow even in light 3D drops to the lightest 3D look, never to 2D
			apply_level(EraLook.LOW, false)
			_notice("خففنا الرسوميات عشان اللعب يبقى أنعم (F10 للتغيير)")
			return
		apply_level(quality.level, false)
		_notice("خففنا الرسوميات عشان اللعب يبقى أنعم (F10 للتغيير)")


var _notice_label: Label = null
var _nav_t := 1.0


func drop_notice() -> void:
	if is_instance_valid(_notice_label):
		_notice_label.get_parent().queue_free()
	_notice_label = null


func _notice(text: String) -> void:
	drop_notice()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(8, 150)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("ffe9a8"))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	layer.add_child(lbl)
	_notice_label = lbl
	get_tree().create_timer(4.0).timeout.connect(layer.queue_free)   # dropped by Godot if already freed


## Small things are not worth drawing (or shadowing) from across the map.
func _cull_small(n: Node) -> void:
	if n == _actor_root or n == player:
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.visibility_range_end == 0.0:
			var size := (mi.global_transform.basis * mi.mesh.get_aabb().size).length()
			var far := cull_distance(size)
			if far > 0.0:
				mi.visibility_range_end = far
			if size < 0.5:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_cull_small(ch)


## Draw distance for a mesh of this diagonal in metres; 0 = never culled.
static func cull_distance(size: float) -> float:
	if size < 1.0:
		return 35.0
	if size < 2.5:
		return 55.0
	return 0.0


func _physics_process(delta: float) -> void:
	if player == null or _warming:
		return
	_t += delta
	if not frozen:
		_yaw -= Input.get_axis("cam_left", "cam_right") * CAM_STICK_SPEED * delta
		_pitch = clampf(_pitch + Input.get_axis("cam_up", "cam_down") * CAM_STICK_SPEED * 0.6 * delta, 0.12, 1.1)
		if Input.is_action_just_pressed("quality_toggle"):
			toggle_quality()
		if Input.is_action_just_pressed("fps_toggle"):
			_fps_label().visible = not _fps_label().visible
		_fps_acc += delta
		if _fps_acc >= 0.25:
			_fps_acc = 0.0
			if _fps_label().visible:
				_fps_label().text = "%d FPS" % Engine.get_frames_per_second()
	var dir := Vector2.ZERO
	if not frozen:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir.length() > 0.05:
		var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0, -sin(_yaw))
		var mv := (right * dir.x + fwd * -dir.y).normalized()
		var running := Input.is_action_pressed("sprint")
		var np := _pos + mv * (RUN_SPEED if running else WALK_SPEED) * delta
		np = _resolve(np)
		var moved := Vector2(np.x - _pos.x, np.z - _pos.z).length() > 0.3 * WALK_SPEED * delta
		_pos = np
		_pos.y = ground_y(_pos.x, _pos.z)
		player.rotation.y = lerp_angle(player.rotation.y, atan2(mv.x, mv.z), minf(1.0, delta * 12.0))
		player.play("Sprint" if running else "Walk")
		_moving = true
		# V12.7: surface-based footsteps (the 3D walk was silent); cadence follows walk/run speed
		_step_t -= delta
		if _step_t <= 0.0 and moved:   # no steps while pushing into a wall
			_step_t = STEP_RUN if running else STEP_WALK
			Sound.play_footstep(Sound.surface_for(era_id, _current_zone))
	else:
		player.play("Idle")
		_moving = false
		_step_t = 0.12   # first step lands just after the stick moves, not on the same frame
	player.position = _pos
	_update_camera(delta)
	look.follow(_pos, delta)
	_nav_t += delta
	if _nav != null and _nav_t >= 1.0 / 15.0:   # redrawing the map every tick costs more than it shows
		_nav_t = 0.0
		var marks: Array = []
		for p: Dictionary in points:
			if p["kind"] == "npc":
				var n := p.get("node") as Node3D
				marks.append({"pos": n.position if n != null else p["pos"], "c": "npc", "name": str(p.get("name", ""))})
			elif p["kind"] == "object" and Skills.has("eagle_eye"):
				marks.append({"pos": p["pos"], "c": "clue"})  # the perk reveals evidence objects on the map
		for pk: Dictionary in _pickups:
			var pn := pk.get("node") as Node3D
			if pn != null:
				marks.append({"pos": pn.position, "c": "coin"})
		_nav.update_nav(_yaw, _pos, marks)
	_animate_props(delta)
	_check_zone()
	_check_pickups()
	_check_flashbacks()
	_update_focus(false)
	_wander_npcs(delta)
	_fade_labels()
	_react_npcs(delta)


func _resolve(p: Vector3) -> Vector3:
	p.x = clampf(p.x, -WORLD_W * 0.5 - 8.0, WORLD_W * 0.5 + 10.0)
	p.z = clampf(p.z, -WORLD_D * 0.5 - 10.0, 44.0)
	for o: Array in obstacles:
		var c: Vector2 = o[0]
		var d := Vector2(p.x, p.z) - c
		var r: float = float(o[1]) + 0.45
		if d.length() < r:
			var n := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
			p.x = c.x + n.x * r
			p.z = c.y + n.y * r
	for a: Actor3D in actors.values():
		var d := Vector2(p.x - a.position.x, p.z - a.position.z)
		if d.length() < 0.8:
			var n := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
			p.x = a.position.x + n.x * 0.8
			p.z = a.position.z + n.y * 0.8
	return p


func _update_camera(delta: float) -> void:
	var target := _pos + Vector3(0, 1.5, 0)
	var off := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _dist
	var want := target + off * clear_boom(target, off, obstacles)
	cam.position = want if delta >= 1.0 else cam.position.lerp(want, minf(1.0, delta * 7.0))
	cam.look_at(target, Vector3.UP)


## Share of the camera boom to use so the camera never ends up inside a solid prop.
static func clear_boom(target: Vector3, off: Vector3, solids: Array) -> float:
	var share := 1.0
	while share > 0.35:
		var p := Vector2(target.x + off.x * share, target.z + off.z * share)
		var hit := false
		for o: Array in solids:
			if float(o[1]) >= 1.0 and p.distance_to(o[0]) < float(o[1]) + 0.4:
				hit = true
				break
		if not hit:
			return share
		share -= 0.05
	return share


func _animate_props(delta: float) -> void:
	for n: Node in get_tree().get_nodes_in_group("spin"):
		(n as Node3D).rotation.y += delta * 1.6
		(n as Node3D).position.y = (n as Node3D).position.y + sin(_t * 2.0) * 0.0015
	for n: Node in get_tree().get_nodes_in_group("pulse"):
		var s := 1.0 + 0.12 * sin(_t * 3.0)
		(n as Node3D).scale = Vector3(s, 1, s)
	for n: Node in get_tree().get_nodes_in_group("flicker"):
		var flick := 2.0 + 0.5 * sin(_t * 11.0) + 0.3 * sin(_t * 23.0 + 1.0)
		(n as OmniLight3D).light_energy = lerpf(0.1, flick, _night)   # fires glow at night, rest by day


func _check_zone() -> void:
	var best := ""
	var bd := ZONE_RADIUS
	for id: String in zones:
		var c: Vector3 = zones[id]
		var d := Vector2(_pos.x - c.x, _pos.z - c.z).length()
		if d < bd:
			bd = d
			best = id
	if best != "" and best != _current_zone:
		_current_zone = best
		zone_entered.emit(best)


## Where a focus point is now. NPCs walk their routines, so the spawn "pos" goes stale within
## seconds; focusing on it made E talk to whoever had spawned nearest, not to the person in front
## of the player (the "I talk to one, another answers" glitch).
static func point_pos(p: Dictionary) -> Vector3:
	var n: Variant = p.get("node")
	if is_instance_valid(n) and n is Node3D:
		return (n as Node3D).position
	return p["pos"]


## Which point E talks to. Pure (tested in test_focus_pick.gd): within REACH, the one in front of
## the camera wins over one beside or behind, and the current focus keeps the slot unless another
## is clearly better, so two NPCs standing close do not flip the prompt between key press and talk.
static func pick_focus(pts: Array, me: Vector2, fwd: Vector2, current: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_s := INF
	var cur_s := INF
	for p: Dictionary in pts:
		var pp := point_pos(p)
		var to := Vector2(pp.x, pp.z) - me
		var d := to.length()
		if d >= REACH:
			continue
		var facing := 1.0
		if fwd != Vector2.ZERO and d > 0.05:
			facing = fwd.dot(to / d)   # 1 ahead, -1 behind
		var s := d * (1.0 + 0.75 * (1.0 - facing))
		if p.get("id") == current.get("id") and p.get("kind") == current.get("kind"):
			cur_s = s
		if s < best_s:
			best_s = s
			best = p
	if cur_s < INF and best_s > cur_s * 0.8:
		for p: Dictionary in pts:
			if p.get("id") == current.get("id") and p.get("kind") == current.get("kind"):
				return p
	return best


func _update_focus(force: bool) -> void:
	var fwd := Vector2.ZERO
	if cam != null:
		var f3 := -cam.global_transform.basis.z
		fwd = Vector2(f3.x, f3.z).normalized()
	var best := pick_focus(points, Vector2(_pos.x, _pos.z), fwd, nearest)
	var changed: bool = best.get("id", "") != nearest.get("id", "") or best.get("kind", "") != nearest.get("kind", "")
	if changed or force:
		nearest = best
		if nearest.is_empty():
			focus_changed.emit("", "")
		else:
			focus_changed.emit(str(nearest["kind"]), str(nearest["id"]))


## Name tags: readable up close, gone far away — far labels only stack over each other and
## under the minimap. Fade 9..14m, hidden beyond.
func _fade_labels() -> void:
	for id: String in actors:
		var a := actors[id] as Actor3D
		if a == null or a.label == null:
			continue
		var d := _pos.distance_to(a.position)
		if d >= 14.0 or _under_hud(a.label.global_position):
			a.label.visible = false
		else:
			a.label.visible = true
			a.label.modulate.a = clampf(1.0 - (d - 9.0) / 5.0, 0.0, 1.0)


## Screen areas (640x360 UI space) owned by the HUD: a name tag never draws over them.
const HUD_RECTS: Array[Rect2] = [Rect2(0, 0, 640, 40), Rect2(0, 0, 200, 125), Rect2(500, 0, 140, 148)]


static func in_hud_area(screen_pos: Vector2) -> bool:
	for rect: Rect2 in HUD_RECTS:
		if rect.grow_individual(24, 4, 24, 4).has_point(screen_pos):
			return true
	return false


func _under_hud(world_pos: Vector3) -> bool:
	return cam != null and not cam.is_position_behind(world_pos) and in_hud_area(cam.unproject_position(world_pos))


## Free reactions: NPCs notice the player — turn to face them up close, drift back after.
func _react_npcs(delta: float) -> void:
	for id: String in actors:
		var a := actors[id] as Actor3D
		if a == null:
			continue
		var to_p := Vector2(_pos.x - a.position.x, _pos.z - a.position.z)
		if (_wander.get(id, {}) as Dictionary).get("walking", false):
			continue  # while walking, the routine owns the facing
		var want: float
		if to_p.length() < 4.5:
			want = atan2(_pos.x - a.position.x, _pos.z - a.position.z)
		else:
			want = float(_base_yaw.get(id, a.rotation.y))
		a.rotation.y = lerp_angle(a.rotation.y, want, minf(1.0, delta * 6.0))


## Daily routines: walk-pause-work cycles. Each NPC does their place's job — work a
## spell at a spot (Interact/Idle_Talking), haul a parcel home, or take a short stroll.
## They pause and turn to the player when close, and hold still while dialogue is open.
func _wander_npcs(delta: float) -> void:
	if frozen:
		return
	for id: String in actors:
		var a := actors[id] as Actor3D
		var w := _wander.get(id, {}) as Dictionary
		if a == null or w.is_empty():
			continue
		if Vector2(_pos.x - a.position.x, _pos.z - a.position.z).length() < 4.5:
			if w["walking"]:
				w["walking"] = false
				w["wait"] = 1.5
				a.play("Idle_Talking" if int(hash(id)) % 2 == 0 else "Idle")
			continue
		var rng := w["rng"] as RandomNumberGenerator
		var home: Vector3 = w["home"]
		var role: String = w["role"]
		var mode: String = w["mode"]
		if w["walking"]:
			var target: Vector3 = w["target"]
			var d := Vector2(target.x - a.position.x, target.z - a.position.z)
			if d.length() >= 0.35:
				var step := d.normalized() * minf(1.7 * delta, d.length())
				a.position = _resolve_npc(a.position + Vector3(step.x, 0.0, step.y))
				a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.y), minf(1.0, delta * 8.0))
			else:
				w["walking"] = false
				if mode == "towork":
					w["mode"] = "atwork"
					w["work_t"] = rng.randf_range(3.0, 6.0)
					a.play(_role_work_anim(role))
				elif mode == "carryhome":
					a.set_carry(false)
					w["mode"] = "idle"
					w["wait"] = rng.randf_range(2.0, 5.0)
					a.play("Idle_Talking" if int(hash(id)) % 2 == 0 else "Idle")
				else:
					w["mode"] = "idle"
					w["wait"] = rng.randf_range(2.5, 6.0)
					a.play("Idle_Talking" if int(hash(id)) % 2 == 0 else "Idle")
		elif mode == "atwork":
			w["work_t"] = float(w["work_t"]) - delta
			if float(w["work_t"]) <= 0.0:
				if _role_carries(role) and rng.randf() < 0.6:
					a.set_carry(true, Color("a8643a") if role == "porter" else Color("8a7a5a"))
					w["target"] = home
					w["mode"] = "carryhome"
					w["walking"] = true
					a.play("Walk")
				else:
					w["mode"] = "idle"
					w["wait"] = rng.randf_range(1.5, 4.0)
					a.play("Idle")
		else:
			w["wait"] = float(w["wait"]) - delta
			if float(w["wait"]) <= 0.0:
				if role != "villager" and rng.randf() < 0.55:
					# a work spell at a spot near the post
					var t := _resolve_npc(home + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0)))
					if Vector2(t.x - a.position.x, t.z - a.position.z).length() > 0.6:
						w["target"] = t
						w["mode"] = "towork"
						w["walking"] = true
						a.play("Walk")
					else:
						w["wait"] = 2.0
				else:
					var ang := rng.randf_range(0.0, TAU)
					var rad := rng.randf_range(1.5, 4.0)
					var t2 := _resolve_npc(home + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad))
					if Vector2(t2.x - a.position.x, t2.z - a.position.z).length() > 0.6:
						w["target"] = t2
						w["mode"] = "wander"
						w["walking"] = true
						a.play("Walk")
					else:
						w["wait"] = 2.0
		for p: Dictionary in points:
			if p.get("kind") == "npc" and p.get("id") == id:
				p["pos"] = a.position  # keep the E-interaction focus on the moving NPC
				break


## What this place's people do all day: workers build and haul, porters carry,
## vendors tend their stall and haggle, camp folk do chores. Others just drift.
func _role_for(loc: String) -> String:
	match loc:
		"pyramid_ramp", "workers_fire":
			return "worker"
		"nile_dock", "river_dock":
			return "porter"
		"spice_market":
			return "vendor"
		"fish_rack", "fire_pit", "riverbank":
			return "chore"
		_:
			return "villager"


func _role_work_anim(role: String) -> String:
	return "Idle_Talking" if role == "vendor" else "Interact"


func _role_carries(role: String) -> bool:
	return role == "worker" or role == "porter"


func _resolve_npc(p: Vector3) -> Vector3:
	p.x = clampf(p.x, -WORLD_W * 0.5 - 8.0, WORLD_W * 0.5 + 10.0)
	p.z = clampf(p.z, -WORLD_D * 0.5 - 10.0, 44.0)
	for o: Array in obstacles:
		var c: Vector2 = o[0]
		var d := Vector2(p.x, p.z) - c
		var r: float = float(o[1]) + 0.3
		if d.length() < r:
			var n := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
			p.x = c.x + n.x * r
			p.z = c.y + n.y * r
	p.y = ground_y(p.x, p.z)
	return p


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= (event as InputEventMouseMotion).relative.x * 0.006
		_pitch = clampf(_pitch + (event as InputEventMouseMotion).relative.y * 0.004, 0.12, 1.1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(4.0, _dist - 0.8)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(18.0, _dist + 0.8)
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var k := event as InputEventKey
		if k.keycode == KEY_BRACKETLEFT or k.keycode == KEY_Q:
			_yaw += 0.18
		elif k.keycode == KEY_BRACKETRIGHT or k.keycode == KEY_R:
			_yaw -= 0.18
		elif event.is_action_pressed("interact") and not nearest.is_empty():
			activated.emit(str(nearest["kind"]), str(nearest["id"]))
			get_viewport().set_input_as_handled()
