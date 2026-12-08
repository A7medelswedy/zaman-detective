extends Node
## QA only (V14.1), driven by tools/qa/perf_probe.ps1: runs one era in the real window, walks the
## player through every place for ZAMAN_PERF_SECONDS and appends one JSON line of Performance
## monitors to ZAMAN_PERF_OUT. ZAMAN_PERF_LEVEL = default | high | web | low.

const WARMUP := 4.0
const SPEED := 7.4

var _world: Realm3D
var _scene: Node
var _stops: Array = []
var _next := 0
var _t := 0.0
var _last_usec := 0
var _frames: PackedFloat32Array = []
var _sums := {"draw_calls": 0.0, "primitives": 0.0, "objects": 0.0, "video_mb": 0.0,
	"texture_mb": 0.0, "process_ms": 0.0, "physics_ms": 0.0, "gpu_ms": 0.0, "cpu_ms": 0.0}
var _samples := 0
var _sample_t := 0.0
var _seconds := 60.0


func _ready() -> void:
	if OS.get_environment("ZAMAN_PERF_SECONDS") != "":
		_seconds = float(OS.get_environment("ZAMAN_PERF_SECONDS"))
	var size := OS.get_environment("ZAMAN_PERF_SIZE").split("x")
	if size.size() == 2:
		if int(size[0]) >= DisplayServer.screen_get_size().x:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_size(Vector2i(int(size[0]), int(size[1])))
			DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_scene = load("res://scenes/eras/%s.tscn" % OS.get_environment("ZAMAN_DEBUG_ERA")).instantiate()
	add_child(_scene)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(_delta: float) -> void:
	if _world == null:
		_world = _scene.get("w3d") as Realm3D
		if _world == null:
			return
		var level := OS.get_environment("ZAMAN_PERF_LEVEL")
		if level in ["high", "web", "low"]:
			_world._auto_quality = false
			_world.apply_level(["low", "web", "high"].find(level), false)
		for id: String in _world.zones:
			_stops.append(_world.zones[id] + Vector3(2.5, 0, 4.0))
		if OS.get_environment("ZAMAN_PERF_WALKMAP") != "":
			_walkmap()
			get_tree().quit()
			return
		_last_usec = Time.get_ticks_usec()
		return
	var now := Time.get_ticks_usec()
	var dt := (now - _last_usec) / 1000000.0
	_last_usec = now
	_t += dt
	_walk(dt)
	if _t < WARMUP:
		return
	_frames.append(dt * 1000.0)
	_sample_t += dt
	if _sample_t >= 0.5:
		_sample_t = 0.0
		_sample()
	if _t >= WARMUP + _seconds:
		_report()
		set_process(false)
		get_tree().quit()


## Flood fill from the arrival point with the game's own collision: which places, people and clues
## can the player actually walk to?
func _walkmap() -> void:
	const CELL := 0.4
	var start := Vector2i(roundi(_world._pos.x / CELL), roundi(_world._pos.z / CELL))
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if seen.has(n):
				continue
			var p := Vector3(n.x * CELL, 0, n.y * CELL)
			if _world._resolve(p).distance_to(p) > 0.01:
				continue
			seen[n] = true
			queue.append(n)
	var goals: Array = []
	for id: String in _world.zones:
		goals.append(["zone " + id, _world.zones[id] + Vector3(2.5, 0, 4.0), 4.0])
	for p: Dictionary in _world.points:
		goals.append([str(p["kind"]) + " " + str(p["id"]), p["pos"], Realm3D.REACH - 0.2])
	var missed: Array = []
	for g: Array in goals:
		var pos: Vector3 = g[1]
		var best := 1e9
		for c: Vector2i in seen:
			best = minf(best, Vector2(c.x * CELL - pos.x, c.y * CELL - pos.z).length())
		if best > float(g[2]):
			missed.append("%s (%.1f m)" % [g[0], best])
	print("[WALK] era=%s start=%s free_cells=%d goals=%d unreachable=%s" % [
		OS.get_environment("ZAMAN_DEBUG_ERA"), _world._pos, seen.size(), goals.size(), missed])


## Straight lines between the era's places, camera turned the way we walk (walls are ignored:
## this is a render load tour, not a gameplay test).
func _walk(dt: float) -> void:
	var goal: Vector3 = _stops[_next % _stops.size()]
	var pos: Vector3 = _world._pos
	var to := Vector2(goal.x - pos.x, goal.z - pos.z)
	if to.length() < 1.0:
		_next += 1
		return
	var step := to.normalized() * minf(SPEED * dt, to.length())
	pos += Vector3(step.x, 0, step.y)
	pos.y = _world.ground_y(pos.x, pos.z)
	_world._pos = pos
	_world._yaw = lerp_angle(_world._yaw, atan2(-to.x, -to.y), minf(1.0, dt * 1.5))
	_world.player.rotation.y = atan2(to.x, to.y)


func _sample() -> void:
	var vp := get_viewport().get_viewport_rid()
	_samples += 1
	_sums["draw_calls"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_sums["primitives"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_sums["objects"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	_sums["video_mb"] += Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	_sums["texture_mb"] += Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	_sums["process_ms"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_sums["physics_ms"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_sums["gpu_ms"] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_sums["cpu_ms"] += RenderingServer.viewport_get_measured_render_time_cpu(vp)


func _report() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var total := 0.0
	for f: float in sorted:
		total += f
	var n := sorted.size()
	# "1% low" = FPS of the 99th percentile frame; "min" = the single worst frame.
	var out := {
		"era": OS.get_environment("ZAMAN_DEBUG_ERA"), "level": OS.get_environment("ZAMAN_PERF_LEVEL"),
		"applied_level": _world.look.level, "size": "%dx%d" % [get_window().size.x, get_window().size.y],
		"gpu": RenderingServer.get_video_adapter_name(), "frames": n,
		"avg_fps": snappedf(n * 1000.0 / total, 0.1),
		"low1_fps": snappedf(1000.0 / sorted[int((n - 1) * 0.99)], 0.1),
		"min_fps": snappedf(1000.0 / sorted[n - 1], 0.1),
		"frame_ms": snappedf(total / n, 0.01),
	}
	for k: String in _sums:
		out[k] = snappedf(_sums[k] / maxi(_samples, 1), 0.01)
	var path := OS.get_environment("ZAMAN_PERF_OUT")
	if path != "":
		var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(out))
		f.close()
	print("[PERF] ", JSON.stringify(out))
