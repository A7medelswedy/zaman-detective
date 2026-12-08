extends Node
## Recording aid only (runs when env ZAMAN_DEMO is set, never in a shipped session): plays the era like a normal
## person would. It steers the real Realm3D player with the real input actions (walk, sprint, interact), pauses,
## looks around, talks to characters through the real dialogue panel, examines objects and ends with the accusation.
## ZAMAN_DEMO = comma list of ids to visit in order (npc ids and object ids); "accuse" at the end opens the accusation.

var scene: Node
var _held: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	while scene == null or scene.get("w3d") == null or GameState.engine == null:
		await get_tree().process_frame
	var w3d: Realm3D = scene.get("w3d")
	while _tour_active():
		await get_tree().process_frame  # a real first-run tour is still on screen: wait it out like a player would
	await _wait(2.5)
	await _look_around(w3d, 1.4)
	for step in OS.get_environment("ZAMAN_DEMO").split(","):
		step = step.strip_edges()
		if step == "":
			continue
		if step == "accuse":
			await _accuse()
			continue
		await _visit(w3d, step)
		await _wait(0.8)
	_release_all()


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _hold(action: String, on: bool) -> void:
	if on and not _held.has(action):
		Input.action_press(action)
		_held.append(action)
	elif not on and _held.has(action):
		Input.action_release(action)
		_held.erase(action)


func _release_all() -> void:
	for a in _held.duplicate():
		_hold(a, false)


func _find_point(w3d: Realm3D, id: String) -> Dictionary:
	for p: Dictionary in w3d.points:
		if str(p.get("id", "")) == id:
			return p
	return {}


func _target_pos(p: Dictionary) -> Vector3:
	var n := p.get("node") as Node3D
	return n.position if n != null else p["pos"]


func _look_around(w3d: Realm3D, secs: float) -> void:
	var y0: float = w3d.get("_yaw")
	var t := 0.0
	while t < secs:
		var f := t / secs
		w3d.set("_yaw", y0 + sin(f * TAU) * 0.55)
		await get_tree().process_frame
		t += get_process_delta_time()
	w3d.set("_yaw", y0)


## Walk toward a point the way a person does: turn first, then move, sprint when far, a short pause on the way.
func _walk_to(w3d: Realm3D, id: String) -> bool:
	var p := _find_point(w3d, id)
	if p.is_empty():
		return false
	var elapsed := 0.0
	var paused := false
	while elapsed < 60.0:
		var me: Vector3 = w3d.get("_pos")
		var tp := _target_pos(p)
		var dx := tp.x - me.x
		var dz := tp.z - me.z
		var dist := Vector2(dx, dz).length()
		var near := w3d.nearest
		if not near.is_empty() and str(near.get("id", "")) == id:
			break
		if dist < 1.4:
			break
		var want := atan2(-dx, -dz)
		var yaw: float = w3d.get("_yaw")
		w3d.set("_yaw", lerp_angle(yaw, want, minf(1.0, get_process_delta_time() * 3.0)))
		var aligned := absf(angle_difference(yaw, want)) < 0.5
		_hold("move_up", aligned)
		_hold("sprint", dist > 14.0)
		if not paused and dist < 10.0 and elapsed > 4.0:
			paused = true
			_release_all()
			await _look_around(w3d, 1.6)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	_release_all()
	return true


func _press_interact() -> void:
	for ev: InputEvent in InputMap.action_get_events("interact"):
		if ev is InputEventKey:
			var k := (ev as InputEventKey).duplicate() as InputEventKey
			k.pressed = true
			Input.parse_input_event(k)
			await get_tree().process_frame
			k = k.duplicate() as InputEventKey
			k.pressed = false
			Input.parse_input_event(k)
			return


func _visit(w3d: Realm3D, id: String) -> void:
	var p := _find_point(w3d, id)
	if p.is_empty():
		return
	if not await _walk_to(w3d, id):
		return
	await _wait(0.6)
	await _press_interact()
	await _wait(0.5)
	var dlg: DialoguePanel = scene.get("dialogue")
	if str(p.get("kind", "")) == "npc" and dlg != null and dlg.visible:
		await _wait(5.5)  # the greeting is spoken and read
		for q in _questions(id):
			dlg.input.text = q
			dlg._send()
			await _wait(4.5)
			dlg.finish_typing()
			await _wait(2.5)
		dlg.close()
		await _wait(0.4)
	else:
		await _wait(3.2)  # the toast with the new clue


func _questions(_id: String) -> Array[String]:
	return ["ماذا حدث ليلة الحادثة؟", "أين كنت وقت الواقعة؟"]


func _accuse() -> void:
	if scene.has_method("_open_accuse"):
		scene.call("_open_accuse")
	await _wait(4.0)
	if scene.has_method("_debug_end"):
		scene.call("_debug_end")
	await _wait(6.0)


func _tour_active() -> bool:
	for c in scene.get_children():
		if c is IntroTour:
			return true
	return false
