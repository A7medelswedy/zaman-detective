class_name Atmosphere
extends Node2D
## Dynamic lighting + weather for an era scene (all procedural, no assets).
## - day/night tint: driven by `time_of_day` (0..1, 0.0 = midnight, 0.5 = noon).
##   The V3 clock will call set_time_of_day(); until then it can be set manually.
## - fire flicker: every light registered with add_fire() flickers each frame.
## - god rays: slanted translucent shafts (used in the pharaonic temple).
## - weather: "none" | "sandstorm" | "rain" (CPUParticles2D, cheap on web).

var time_of_day: float = 0.5
var base_tint: Color = Color.WHITE
var weather: String = "none"

var _mod: CanvasModulate
var _fires: Array[PointLight2D] = []
var _fire_base: Array[float] = []
var _t: float = 0.0
var _rays: Node2D
var _weather_node: CPUParticles2D

const KEYS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
const TINTS: Array[Color] = [
	Color(0.35, 0.40, 0.65),  # midnight
	Color(0.95, 0.75, 0.65),  # dawn
	Color(1.0, 1.0, 1.0),  # noon
	Color(1.0, 0.72, 0.5),  # dusk
	Color(0.35, 0.40, 0.65),  # midnight again (wraps)
]


## Pure function (unit-testable): colour multiplier for a time of day.
static func tint_for_time(t: float) -> Color:
	var x := fposmod(t, 1.0)
	for i in range(KEYS.size() - 1):
		if x >= KEYS[i] and x <= KEYS[i + 1]:
			var f := (x - KEYS[i]) / (KEYS[i + 1] - KEYS[i])
			return TINTS[i].lerp(TINTS[i + 1], f)
	return TINTS[2]


## Fire flicker multiplier, deterministic from time + phase (unit-testable); stays in [0.7, 1.3].
static func flicker(t: float, phase: float) -> float:
	var v := sin(t * 11.0 + phase) * 0.5 + sin(t * 23.0 + phase * 1.7) * 0.5
	return 1.0 + 0.3 * v


func setup(tint: Color) -> void:
	base_tint = tint
	_mod = CanvasModulate.new()
	add_child(_mod)
	_apply_tint()


func set_time_of_day(t: float) -> void:
	time_of_day = fposmod(t, 1.0)
	_apply_tint()


func _apply_tint() -> void:
	if _mod:
		_mod.color = base_tint * tint_for_time(time_of_day)


func add_fire(light: PointLight2D) -> void:
	_fires.append(light)
	_fire_base.append(light.energy)
	add_child(light)


func clear_fires() -> void:
	for f in _fires:
		f.free()
	_fires.clear()
	_fire_base.clear()


func add_god_rays(origin: Vector2, count: int = 4) -> void:
	_rays = Node2D.new()
	_rays.position = origin
	add_child(_rays)
	for i in count:
		var p := Polygon2D.new()
		var w := 10.0 + 4.0 * i
		var x := -40.0 + 26.0 * i
		p.polygon = PackedVector2Array([Vector2(x, -90), Vector2(x + w, -90), Vector2(x + w + 70, 90), Vector2(x + 70, 90)])
		p.color = Color(1.0, 0.92, 0.6, 0.10)
		_rays.add_child(p)


func set_weather(kind: String, area: Vector2 = Vector2(260, 140)) -> void:
	weather = kind
	if _weather_node:
		_weather_node.queue_free()
		_weather_node = null
	if kind == "none":
		return
	var p := CPUParticles2D.new()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = area
	p.preprocess = 3.0
	if kind == "sandstorm":
		p.amount = 160
		p.lifetime = 2.5
		p.direction = Vector2(1, 0.15)
		p.spread = 12.0
		p.initial_velocity_min = 120.0
		p.initial_velocity_max = 200.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.0
		p.color = Color(0.85, 0.7, 0.4, 0.45)
	elif kind == "rain":
		p.amount = 220
		p.lifetime = 0.8
		p.direction = Vector2(-0.2, 1)
		p.spread = 4.0
		p.initial_velocity_min = 260.0
		p.initial_velocity_max = 320.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 1.5
		p.color = Color(0.7, 0.8, 1.0, 0.55)
	_weather_node = p
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	for i in _fires.size():
		_fires[i].energy = _fire_base[i] * flicker(_t, float(i) * 1.3)
	if _rays:
		_rays.modulate.a = 0.7 + 0.3 * sin(_t * 0.6)
