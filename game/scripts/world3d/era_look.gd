class_name EraLook
extends Node3D
## Per-era lighting and atmosphere (V12.3): sky, colour grade, haze, particles, light shafts,
## birds, lantern pools and the river shader. Presentation only, all procedural (no assets).
## Realm3D owns the clock; this node only colours what the clock says.

const HIGH := 2   # F10 only: SSAO, glow, long shadows, full resolution
const WEB := 1    # balanced, the default (desktop and browser): no SSAO or glow, short shadows
const LOW := 0    # weak GPUs: no shadows, shafts or particles, lower 3D resolution
const RENDER_SCALE := [0.7, 0.85, 1.0]          # by level; the UI stays at full resolution
const SHADOW_DISTANCE := [0.0, 45.0, 70.0]
const WEB_LOW_SCALE := 0.6                      # browser light level: fewer 3D pixels to fill

## day_sky_* / day_fog / sun tint are blended in by daylight, so night stays night.
const LOOKS := {
	"prehistoric": {  # cool dawn, warm embers
		"sky_top": Color("3d6f9e"), "sky_horizon": Color("c3d4dc"), "fog": Color("a9bfcc"),
		"sun": Color("ffe2c4"), "mix": 0.7, "sun_energy": 1.12, "ambient": Color("9fb8d6"), "ambient_energy": 1.0,
		"sun_yaw": -25.0, "sun_pitch": 1.2, "fog_density": 0.0035, "fog_height_density": 0.04,
		"exposure": 0.82, "saturation": 1.05, "contrast": 1.17,
		"grade": [Color("02070c"), Color("7a7e7c"), Color("fff6ea")],
		"cloud": 0.55, "mote": Color(0.85, 0.92, 1.0, 0.35), "mote_count": 90, "wind": 0.15,
		"shaft": Color(1.0, 0.86, 0.66, 0.10), "water_deep": Color("14404c"), "water_shallow": Color("5f8c86"),
	},
	"pharaonic": {  # gold light, cool lapis shadows (V13.1: was one orange wash at dawn)
		"sky_top": Color("2563c4"), "sky_horizon": Color("dcdcc8"), "fog": Color("c9ccc4"),
		"sun": Color("fff1dc"), "mix": 0.95, "sun_energy": 1.22, "ambient": Color("6f90dc"), "ambient_energy": 1.02,
		"sun_yaw": 20.0, "sun_pitch": 1.35, "fog_density": 0.0026, "fog_height_density": 0.0,
		"exposure": 0.86, "saturation": 0.97, "contrast": 1.17,
		"grade": [Color("05060a"), Color("7c7872"), Color("fff7e4")],
		"cloud": 0.18, "mote": Color(1.0, 0.82, 0.5, 0.5), "mote_count": 150, "wind": 1.6,
		"shaft": Color(1.0, 0.78, 0.42, 0.12), "water_deep": Color("063a52"), "water_shallow": Color("2f7a72"),
	},
	"fatimid": {  # dusty amber, lantern light
		"sky_top": Color("4a4f82"), "sky_horizon": Color("e8a062"), "fog": Color("a8929a"),
		# V13.1: less haze and ambient fill, more contrast (the square read flat and pink-beige)
		"sun": Color("ffcf9a"), "mix": 0.8, "sun_energy": 1.36, "ambient": Color("8c94c8"), "ambient_energy": 0.9,
		"sun_yaw": 190.0, "sun_pitch": 1.15, "fog_density": 0.0018, "fog_height_density": 0.012,
		"exposure": 0.96, "saturation": 1.04, "contrast": 1.22,
		"grade": [Color("07060e"), Color("827a76"), Color("fff1da")],
		"cloud": 0.4, "mote": Color(1.0, 0.72, 0.45, 0.4), "mote_count": 120, "wind": 0.5,
		"shaft": Color(1.0, 0.65, 0.32, 0.11), "water_deep": Color("1e3a48"), "water_shallow": Color("8a7a5e"),
	},
}

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color;
uniform float cloud_amount = 0.3;
uniform float night = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.13; a *= 0.5; }
	return v;
}
void sky() {
	float up = EYEDIR.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45));
	vec2 uv = EYEDIR.xz / (max(up, 0.0) + 0.12);
	float c = smoothstep(0.5, 0.82, fbm(uv * vec2(0.7, 1.9))) * cloud_amount * smoothstep(0.0, 0.14, up);
	col = mix(col, mix(horizon_color, vec3(1.0), 0.45 * (1.0 - night)), c);
	if (LIGHT0_ENABLED) {
		float d = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (pow(d, 900.0) * 3.0 + pow(d, 12.0) * 0.28) * (1.0 - night * 0.7);
	}
	col += vec3(step(0.9975, hash(floor(EYEDIR.xz / (abs(up) + 0.3) * 260.0)))) * smoothstep(0.8, 1.0, night) * step(0.05, up) * 0.7;
	COLOR = mix(col, ground_color, smoothstep(0.0, -0.12, up));
}
"""

## The bank falls into the river between z=41 and z=46, so the shore is a function of world z
## (no depth texture: identical on desktop and web).
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color;
uniform vec3 shallow_color : source_color;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(waves, wpos.xz * 0.055 + vec2(TIME * 0.018, TIME * 0.006)).rgb;
	vec3 b = texture(waves, wpos.xz * 0.13 + vec2(-TIME * 0.027, TIME * 0.011)).rgb;
	NORMAL_MAP = mix(a, b, 0.5);
	NORMAL_MAP_DEPTH = 0.55;
	float out_from_bank = wpos.z - 43.2;
	float deep = smoothstep(0.0, 6.0, out_from_bank);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(shallow_color, deep_color, deep);
	float lap = sin(out_from_bank * 5.0 - TIME * 1.7 + a.x * 9.0) * 0.5 + 0.5;
	float foam = (1.0 - smoothstep(0.0, 1.7, out_from_bank)) * smoothstep(0.55, 0.95, lap * 0.6 + b.y * 0.55);
	ALBEDO = mix(col, vec3(0.86, 0.84, 0.76), foam);
	ROUGHNESS = mix(0.07, 0.6, foam);
	METALLIC = 0.05;
	SPECULAR = 0.45;
	EMISSION = col * fresnel * 0.12;
	ALPHA = clamp(mix(0.55, 0.96, deep) + fresnel * 0.3 + foam, 0.0, 1.0);
}
"""

const SHAFT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 tint : source_color;
uniform float strength = 1.0;
void fragment() {
	float across = pow(sin(UV.x * PI), 2.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.7, UV.y);
	float breathe = 0.8 + 0.2 * sin(TIME * 0.6 + UV.x * 7.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * across * along * breathe * strength * smoothstep(3.0, 12.0, -VERTEX.z);
}
"""

var era_id := "pharaonic"
var level := HIGH
var look: Dictionary = LOOKS["pharaonic"]
var env: Environment
var sun: DirectionalLight3D
var _sky_mat: ShaderMaterial
var _motes: CPUParticles3D
var _fire_fx: Array[CPUParticles3D] = []
var _shafts: Node3D
var _shaft_mat: ShaderMaterial
var _birds: Node3D
var _t := 0.0


func setup(p_era: String, p_env: Environment, p_sun: DirectionalLight3D) -> void:
	era_id = p_era
	look = LOOKS.get(p_era, LOOKS["pharaonic"])
	env = p_env
	sun = p_sun
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sh
	_sky_mat.set_shader_parameter("cloud_amount", look["cloud"])
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = look["exposure"]
	env.fog_enabled = true
	env.fog_density = look["fog_density"]
	env.fog_sky_affect = 0.25
	env.fog_sun_scatter = 0.25
	env.fog_height = 0.6
	env.fog_height_density = look["fog_height_density"]
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.glow_intensity = 0.5
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = look["saturation"]
	env.adjustment_contrast = look["contrast"]
	env.adjustment_color_correction = grade_texture(look["grade"])
	sun.shadow_blur = 1.8
	sun.shadow_opacity = 0.78 if era_id == "pharaonic" else 0.66
	set_level(level)


## Split tone: shadows pulled to the first colour, highlights capped by the last.
static func grade_texture(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([stops[0], stops[1], stops[2]])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


## k = a Realm3D day/night sample; night is 0 (day) .. 1 (night).
func apply_time(elev: float, azim: float, light: Color, energy: float, ambient: float,
		top: Color, horizon: Color, fog: Color, night: float) -> void:
	var day := 1.0 - night * 0.7   # dawn (night 0.75) still carries about half of the era colour
	var k: float = float(look["mix"]) * day
	var pitch := clampf(elev * float(look["sun_pitch"]), 8.0, 70.0)
	sun.rotation_degrees = Vector3(-pitch, azim + float(look["sun_yaw"]), 0)
	sun.light_color = light.lerp(look["sun"], k)
	sun.light_energy = energy * lerpf(1.0, look["sun_energy"], day)
	var t := top.lerp(look["sky_top"], k)
	var h := horizon.lerp(look["sky_horizon"], k)
	var f := fog.lerp(look["fog"], k)
	env.ambient_light_color = t.lerp(Color.WHITE, 0.55).lerp(look["ambient"], 0.5)
	env.ambient_light_energy = ambient * 1.55 * float(look["ambient_energy"])
	env.fog_light_color = f
	_sky_mat.set_shader_parameter("top_color", t)
	_sky_mat.set_shader_parameter("horizon_color", h)
	_sky_mat.set_shader_parameter("ground_color", f.darkened(0.2))
	_sky_mat.set_shader_parameter("night", night)
	if _shaft_mat != null:
		_shaft_mat.set_shader_parameter("strength", 1.0 - night * 0.75)


func set_level(l: int) -> void:
	level = l
	env.ssao_enabled = l == HIGH
	env.glow_enabled = l == HIGH
	sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if l == HIGH
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	sun.directional_shadow_max_distance = maxf(SHADOW_DISTANCE[l], 1.0)
	if is_inside_tree():
		get_viewport().scaling_3d_scale = WEB_LOW_SCALE if (l == LOW and OS.has_feature("web")) else RENDER_SCALE[l]
		RenderingServer.directional_shadow_atlas_set_size(4096 if l == HIGH else 2048, true)
	env.fog_aerial_perspective = 0.35 if l > LOW else 0.0
	sun.shadow_enabled = l > LOW
	if _motes != null:
		_motes.visible = l > LOW
		_motes.amount = maxi(1, int(look["mote_count"]) / (1 if l == HIGH else 2))
	for p: CPUParticles3D in _fire_fx:
		p.visible = l > LOW
	if _shafts != null:
		_shafts.visible = l > LOW
	if _birds != null:
		_birds.visible = l > LOW


static func water_material(p_era: String, wave_tex: Texture2D) -> ShaderMaterial:
	var l: Dictionary = LOOKS.get(p_era, LOOKS["pharaonic"])
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("waves", wave_tex)
	m.set_shader_parameter("deep_color", l["water_deep"])
	m.set_shader_parameter("shallow_color", l["water_shallow"])
	return m


## Everything that lives in the world. `fires` are the flickering lights the sets already placed.
func populate(zones: Dictionary, ground: Callable, fires: Array) -> void:
	_make_motes()
	for f: Node3D in fires:
		_make_fire_fx(f)
	_make_shafts(zones, ground)
	_make_birds()
	if era_id == "fatimid":
		_make_lanterns(zones, ground)
	set_level(level)


## Dust, mist or blown sand: a box of motes that travels with the player.
func follow(pos: Vector3, delta: float) -> void:
	_t += delta
	if _motes != null:
		_motes.position = pos + Vector3(0, 2.2, 0)
	if _birds != null:
		var i := 0
		for b: Node3D in _birds.get_children():
			var a := _t * 0.09 + i * 0.23
			var r := 30.0 + (i % 3) * 3.0
			b.position = Vector3(cos(a) * r, 15.0 + sin(_t * 0.7 + i) * 0.8 + (i % 4), sin(a) * r * 0.6)
			b.rotation.y = -a
			b.scale.y = 1.0 + sin(_t * 7.0 + i * 1.7) * 0.9
			i += 1


static func _dot_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


static func _particles(size: float, additive: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot_texture()
	m.proximity_fade_enabled = false
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	p.local_coords = false
	return p


static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	for i in colors.size():
		offs.append(float(i) / (colors.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(colors)
	return g


func _make_motes() -> void:
	var wind: float = look["wind"]
	var c: Color = look["mote"]
	_motes = _particles(0.07, true)
	_motes.amount = look["mote_count"]
	_motes.lifetime = 7.0
	_motes.preprocess = 7.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(14, 2.5, 14)
	_motes.direction = Vector3(1, 0.05, 0.2)
	_motes.spread = 35.0
	_motes.gravity = Vector3(wind * 0.2, -0.02, 0)
	_motes.initial_velocity_min = wind * 0.3
	_motes.initial_velocity_max = wind
	_motes.scale_amount_min = 0.4
	_motes.scale_amount_max = 1.2
	_motes.color_ramp = _ramp([Color(c, 0.0), c, c, Color(c, 0.0)])
	add_child(_motes)


## Flame tongues, rising embers and a smoke column on every fire or brazier.
func _make_fire_fx(light: Node3D) -> void:
	var base := to_local(light.global_position) + Vector3(0, -0.6, 0)
	var flame := _particles(0.55, true)
	flame.amount = 22
	flame.lifetime = 0.7
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.16
	flame.direction = Vector3.UP
	flame.spread = 10.0
	flame.gravity = Vector3(0, 1.2, 0)
	flame.initial_velocity_min = 0.4
	flame.initial_velocity_max = 1.0
	flame.color_ramp = _ramp([Color(1.0, 0.75, 0.3, 0.8), Color(1.0, 0.36, 0.08, 0.55), Color(0.6, 0.1, 0.02, 0.0)])
	var embers := _particles(0.06, true)
	embers.amount = 18
	embers.lifetime = 2.4
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.3
	embers.direction = Vector3.UP
	embers.spread = 30.0
	embers.gravity = Vector3(0.25, 0.25, 0)
	embers.initial_velocity_min = 0.5
	embers.initial_velocity_max = 1.4
	embers.color_ramp = _ramp([Color(1.0, 0.8, 0.35, 1.0), Color(1.0, 0.4, 0.1, 0.8), Color(1.0, 0.2, 0.0, 0.0)])
	var smoke := _particles(1.1, false)
	smoke.amount = 16
	smoke.lifetime = 4.5
	smoke.preprocess = 4.5
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.gravity = Vector3(0.22, 0.12, 0)
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.9
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.5
	smoke.color_ramp = _ramp([Color(0.35, 0.32, 0.3, 0.0), Color(0.45, 0.42, 0.4, 0.28), Color(0.6, 0.58, 0.56, 0.0)])
	flame.position = base
	embers.position = base + Vector3(0, 0.2, 0)
	smoke.position = base + Vector3(0, 1.1, 0)
	for p: CPUParticles3D in [flame, embers, smoke]:
		p.preprocess = p.lifetime
		add_child(p)
		_fire_fx.append(p)


func _make_shafts(zones: Dictionary, ground: Callable) -> void:
	_shafts = Node3D.new()
	add_child(_shafts)
	var sh := Shader.new()
	sh.code = SHAFT_SHADER
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = sh
	_shaft_mat.set_shader_parameter("tint", look["shaft"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for c: Vector3 in zones.values():
		for i in 3:
			var q := QuadMesh.new()
			q.size = Vector2(rng.randf_range(0.9, 2.4), 15.0)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = _shaft_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var x := c.x + rng.randf_range(-9.0, 9.0)
			var z := c.z + rng.randf_range(-11.0, -3.0)
			mi.position = Vector3(x, float(ground.call(x, z)) + 6.2, z)
			mi.rotation_degrees = Vector3(0, 34.0, 28.0)
			_shafts.add_child(mi)


func _make_birds() -> void:
	_birds = Node3D.new()
	add_child(_birds)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		st.add_vertex(Vector3(0, 0, -0.16))
		st.add_vertex(Vector3(side * 0.75, 0.18, 0.08))
		st.add_vertex(Vector3(0, 0, 0.16))
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color("2a2420")
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_birds.add_child(mi)
	follow(Vector3.ZERO, 0.0)


## Hanging street lanterns. Emissive glass plus a painted light pool instead of real lights,
## so the Compatibility renderer's per-mesh light limit is not spent on them.
func _make_lanterns(zones: Dictionary, ground: Callable) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("ffb454")
	glass.emission_enabled = true
	glass.emission = Color("ff9a38")
	glass.emission_energy_multiplier = 2.6
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("2e2218")
	var pool := StandardMaterial3D.new()
	pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool.albedo_color = Color(1.0, 0.55, 0.18, 0.32)
	pool.albedo_texture = _dot_texture()
	for c: Vector3 in zones.values():
		for off: Vector2 in [Vector2(-7.5, -4.0), Vector2(7.5, -4.0), Vector2(-6.0, 7.0)]:
			var x := c.x + off.x
			var z := c.z + off.y
			var base := Vector3(x, float(ground.call(x, z)), z)
			_box(base + Vector3(0, 1.4, 0), Vector3(0.12, 2.8, 0.12), iron)
			_box(base + Vector3(0, 2.98, 0), Vector3(0.28, 0.36, 0.28), glass)
			_box(base + Vector3(0, 3.22, 0), Vector3(0.4, 0.1, 0.4), iron)
			var pm := PlaneMesh.new()
			pm.size = Vector2(4.6, 4.6)
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = pool
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = base + Vector3(0, 0.07, 0)
			add_child(mi)


func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
