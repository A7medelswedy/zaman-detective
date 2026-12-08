extends Node
## QA only (V14.4), run by tools/qa/playthrough_window.ps1: plays the REAL main scene in a real window like a
## first-time player (mouse clicks, keys, walking) from title to finale, with a fresh profile. Writes
## screenshots and one JSON line per event (fps, audio, banners, replies, problems) to ZAMAN_PT_OUT.

const SHOT_EVERY := 5.0
const ERAS := ["prehistoric", "pharaonic", "fatimid"]

var _out := ""
var _log: FileAccess
var _main: Node
var _phase := "boot"
var _shot_t := 0.0
var _shots := 0
var _worst_ms := 0.0
var _last_usec := 0
var _held: Array[String] = []


func _ready() -> void:
	_out = OS.get_environment("ZAMAN_PT_OUT")
	DirAccess.make_dir_recursive_absolute(_out)
	_log = FileAccess.open(_out.path_join("events.jsonl"), FileAccess.WRITE)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	_run()


## Tells a closed window apart from a crash or the run's own end.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _log != null:
		_note("problem", {"what": "window close requested from outside the driver"})


func _exit_tree() -> void:
	if _log != null:
		_note("problem" if _phase != "finale" else "exit", {"what": "driver left the tree in phase " + _phase})


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		_worst_ms = maxf(_worst_ms, (now - _last_usec) / 1000.0)
	_last_usec = now
	_shot_t += delta
	if _shot_t >= SHOT_EVERY:
		_shot("tick")


func _note(kind: String, data: Dictionary = {}) -> void:
	var rec := {"t": snappedf(Time.get_ticks_msec() / 1000.0, 0.1), "phase": _phase, "kind": kind}
	rec.merge(data)
	_log.store_line(JSON.stringify(rec))
	_log.flush()
	if kind in ["problem", "phase", "result"]:
		print("[PT] ", JSON.stringify(rec))


func _shot(tag: String) -> void:
	_shot_t = 0.0
	if DisplayServer.get_name() == "headless":
		return
	_shots += 1
	var name := "%03d_%s_%s.jpg" % [_shots, _phase, tag]
	get_viewport().get_texture().get_image().save_jpg(_out.path_join(name), 0.8)
	var playing := 0
	for n: Node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if (n as AudioStreamPlayer).playing:
			playing += 1
	var texts: Array[String] = []
	for n: Node in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and l.text.length() > 24 and texts.size() < 8:
			texts.append(l.text.left(60).replace("\n", " "))
	_note("shot", {"file": name, "fps": Engine.get_frames_per_second(), "worst_ms": roundi(_worst_ms),
		"audio": playing, "peak_db": roundi(AudioServer.get_bus_peak_volume_left_db(0, 0)), "texts": texts})
	_worst_ms = 0.0


func _set_phase(p: String) -> void:
	_phase = p
	_note("phase")


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


## Polls until cond() is true; records a problem and returns false after `secs`.
func _until(cond: Callable, secs: float, what: String) -> bool:
	var left := secs
	while not cond.call():
		await _wait(0.2)
		left -= 0.2
		if left <= 0.0:
			_note("problem", {"what": "timeout: " + what})
			_shot("timeout")
			return false
	return true


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


## A real mouse click on the control; if the button never fires, that is a finding (covered or off screen).
func _click(b: BaseButton, what: String) -> void:
	if b == null or not b.is_visible_in_tree():
		_note("problem", {"what": "button missing or hidden: " + what})
		return
	await get_tree().process_frame  # let containers settle before reading the position
	await get_tree().process_frame
	var hit := [false]
	var mark := func() -> void: hit[0] = true
	b.pressed.connect(mark)
	var pos: Vector2 = get_viewport().get_final_transform() * (b.get_global_transform_with_canvas() * (b.size / 2.0))
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	Input.parse_input_event(move)
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.global_position = pos
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
	if not is_instance_valid(b):
		return
	if b.pressed.is_connected(mark):
		b.pressed.disconnect(mark)
	if not hit[0]:
		var over := get_viewport().gui_get_hovered_control()
		_note("problem", {"what": "click did not reach: " + what, "disabled": b.disabled,
			"over": str(over.get_path()) if over != null else "nothing", "at": str(pos)})
		_shot("noclick")
		if not b.disabled:
			b.pressed.emit()


func _buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	for n: Node in root.find_children("*", "Button", true, false):
		if (n as Button).is_visible_in_tree():
			out.append(n as Button)
	return out


func _button(root: Node, text_part: String) -> Button:
	for b: Button in _buttons(root):
		if text_part in b.text:
			return b
	return null


func _scene() -> Node:
	var s = _main.get("current_scene")
	return s if is_instance_valid(s) else null


func _find_child_of(node: Node, type: Script) -> Node:
	for c: Node in node.get_children():
		if c.get_script() == type:
			return c
	return null


func _run() -> void:
	await _title_and_intro()
	for i in ERAS.size():
		if not await _era(ERAS[i]):
			break
		await _hub(ERAS[i + 1] if i + 1 < ERAS.size() else "")
	await _finale()
	_note("result", {"shots": _shots, "fragments": GameState.fragments.size(), "ending": GameState.ending_id})
	get_tree().quit()


func _title_and_intro() -> void:
	_set_phase("title")
	await _wait(3.0)
	_shot("title")
	await _click(_button(_scene(), "لعبة جديدة"), "title: new game")
	_set_phase("intro")
	if not await _until(func() -> bool: return _scene() is ClockRoomIntro, 8.0, "clock room"):
		return
	while _scene() is ClockRoomIntro:
		await _wait(3.0)
		_shot("line")
		if _scene() is ClockRoomIntro:
			await _key(KEY_ENTER)
			await _wait(0.3)


func _era(era_id: String) -> bool:
	_set_phase(era_id)
	var ready := func() -> bool: return _scene() != null and _scene().get("era_id") == era_id and _scene().get("w3d") != null
	if not await _until(ready, 40.0, "era load " + era_id):
		return false
	var s := _scene()
	await _wait(1.0)
	_shot("arrival")
	var tour := _find_child_of(s, load("res://scripts/ui/intro_tour.gd"))
	if tour != null:
		var left := 120.0
		while is_instance_valid(tour) and left > 0.0:
			await _wait(3.0)
			left -= 3.0
			if is_instance_valid(tour) and not tour.get("_story_on"):
				_shot("tour")
				await _key(KEY_ENTER)
		if is_instance_valid(tour):
			_note("problem", {"what": "intro tour never ended"})
	await _wait(5.0)
	_shot("after_arrival")
	await _panels(s)
	var progress := -1
	for round_no in 5:
		var now := _progress()
		if now == progress or _case_ready():
			break
		progress = now
		_note("round", {"n": round_no, "clues": GameState.engine.owned_clues.size(), "lies_broken": GameState.engine.broken_lies.size()})
		await _visit_all(s)
		await _confront_all(s)
	var e := GameState.engine
	var all_lies: Array = e.case_data.get("lies", [])
	var all_clues: Array = e.case_data.get("clues", [])
	var missing: Array = []
	for c: Dictionary in all_clues:
		if c["id"] not in e.owned_clues:
			missing.append(c["id"])
	_note("result", {"era": era_id, "clues": "%d/%d" % [e.owned_clues.size(), all_clues.size()],
		"lies_broken": "%d/%d" % [e.broken_lies.size(), all_lies.size()], "missing_clues": missing})
	await _court(s)
	return await _accuse(s)


func _progress() -> int:
	var e := GameState.engine
	return e.owned_clues.size() * 100 + e.broken_lies.size() * 10 + e.recorded_statements.size()


func _case_ready() -> bool:
	var e := GameState.engine
	return e.owned_clues.size() == (e.case_data.get("clues", []) as Array).size() \
		and e.broken_lies.size() == (e.case_data.get("lies", []) as Array).size()


## Every panel a new player may open with a key must open, and Esc must close it.
func _panels(s: Node) -> void:
	for spec: Array in [[KEY_N, "notebook"], [KEY_I, "inventory_panel"], [KEY_M, "journey_map"], [KEY_C, "court_screen"], [KEY_ESCAPE, "settings_panel"]]:
		await _key(spec[0])
		await _wait(0.8)
		var p: Control = s.get(spec[1])
		if not p.visible:
			_note("problem", {"what": "key did not open " + str(spec[1])})
			continue
		_shot(spec[1])
		await _key(KEY_ESCAPE)
		await _wait(0.4)
		if p.visible:
			_note("problem", {"what": "Esc does not close " + str(spec[1])})
			if p.has_method("close"):
				p.call("close")
			else:
				p.visible = false
			s.call("_sync_freeze")


func _hold(action: String, on: bool) -> void:
	if on and not _held.has(action):
		Input.action_press(action)
		_held.append(action)
	elif not on and _held.has(action):
		Input.action_release(action)
		_held.erase(action)


func _point(w3d: Realm3D, id: String) -> Dictionary:
	for p: Dictionary in w3d.points:
		if str(p["id"]) == id:
			return p
	return {}


## Walks with the real input actions along the walk grid; true when the game focuses the target.
func _walk_to(s: Node, id: String) -> bool:
	var w3d: Realm3D = s.get("w3d")
	var p := _point(w3d, id)
	if p.is_empty():
		return false
	var me: Vector3 = w3d.get("_pos")
	var target := (p["node"] as Node3D).position
	var target_2d := Vector2(target.x, target.z)
	var way := w3d.walk.path(Vector2(me.x, me.z), target_2d)
	way.append(target_2d)
	var i := 0
	var t := 0.0
	var stuck := 0.0
	var last := Vector2(me.x, me.z)
	var arrived := false
	while t < 60.0 and i < way.size():
		if not w3d.nearest.is_empty() and str(w3d.nearest["id"]) == id:
			arrived = true
			break
		if s.call("_ui_open"):
			await _key(KEY_ESCAPE)
		me = w3d.get("_pos")
		var here := Vector2(me.x, me.z)
		p = _point(w3d, id)  # a time-slot change rebuilds the actors
		if p.is_empty():
			break
		var now_at := (p["node"] as Node3D).position
		if Vector2(now_at.x, now_at.z).distance_to(target_2d) > 1.5:  # people wander: follow what we see
			target_2d = Vector2(now_at.x, now_at.z)
			way = w3d.walk.path(here, target_2d)
			way.append(target_2d)
			i = 0
		if here.distance_to(way[i]) < 0.9:
			i += 1
			continue
		var want := atan2(-(way[i].x - here.x), -(way[i].y - here.y))
		var dt := get_process_delta_time()
		w3d.set("_yaw", lerp_angle(w3d.get("_yaw"), want, minf(1.0, dt * 8.0)))
		_hold("move_up", absf(angle_difference(w3d.get("_yaw"), want)) < 0.7)
		_hold("sprint", way.size() - i > 8)
		await get_tree().process_frame
		t += dt
		stuck += dt
		if stuck > 2.0:
			if here.distance_to(last) < 0.4:
				_note("problem", {"what": "walking stuck near %s going to %s" % [here, id]})
				_shot("stuck")
				w3d.set("_pos", Vector3(way[i].x, w3d.ground_y(way[i].x, way[i].y), way[i].y))
			last = here
			stuck = 0.0
	for a: String in _held.duplicate():
		_hold(a, false)
	await _wait(0.3)
	arrived = arrived or (not w3d.nearest.is_empty() and str(w3d.nearest["id"]) == id)
	if not arrived:
		_note("problem", {"what": "cannot focus %s (nearest=%s, walked %.0f s)" % [id, str(w3d.nearest.get("id", "")), t]})
		_shot("nofocus")
	return arrived


func _visit_all(s: Node) -> void:
	var w3d: Realm3D = s.get("w3d")
	var ids: Array = []
	for p: Dictionary in w3d.points:
		ids.append([p["kind"], p["id"]])
	for entry: Array in ids:
		var id := str(entry[1])
		if _point(w3d, id).is_empty():
			continue  # the schedule moved them off the map in this time slot
		if entry[0] == "object" and str(GameState.engine.get_object(id).get("gives_clue", "")) in GameState.engine.owned_clues:
			continue
		if not await _walk_to(s, id):
			continue
		await _key(KEY_E)
		await _wait(0.6)
		if entry[0] == "npc":
			await _talk(s, id)
		else:
			await _wait(0.6)


func _talk(s: Node, id: String) -> void:
	var dlg: DialoguePanel = s.get("dialogue")
	if not dlg.visible:
		_note("problem", {"what": "E did not open dialogue with " + id})
		return
	_shot("talk_" + id)
	var questions: Array = s.call("suggested_questions")
	for q: String in questions.slice(0, 2):
		await _ask(s, id, q)
	await _click(dlg.close_btn, "dialogue close")
	await _wait(0.4)
	if dlg.visible:
		dlg.close()


func _ask(s: Node, id: String, q: String) -> void:
	var dlg: DialoguePanel = s.get("dialogue")
	s.set("last_reply", {})
	dlg.input.text = q
	var t0 := Time.get_ticks_msec()
	await _click(dlg.send_btn, "send")
	if not await _until(func() -> bool: return not (s.get("last_reply") as Dictionary).is_empty() and not dlg.thinking, 25.0, "reply from " + id):
		return
	var r: Dictionary = s.get("last_reply")
	_note("reply", {"npc": id, "q": q, "ms": Time.get_ticks_msec() - t0, "source": r.get("source", ""),
		"layer": r.get("layer", ""), "say": str(r.get("say", "")).left(300)})
	await _wait(0.8)
	_shot("reply_" + id)
	dlg.finish_typing()
	await _wait(0.4)


func _confront_all(s: Node) -> void:
	var e := GameState.engine
	var w3d: Realm3D = s.get("w3d")
	for st: Dictionary in e.recorded_statements.duplicate():
		var lie := str(st["lie_id"])
		if lie in e.broken_lies:
			continue
		var clue := ""
		for c: String in e.owned_clues:
			if lie in e.get_clue(c).get("contradicts", []):
				clue = c
		var npc := str(st["npc_id"])
		if clue == "" or _point(w3d, npc).is_empty() or not await _walk_to(s, npc):
			continue
		await _key(KEY_E)
		await _wait(0.6)
		var dlg: DialoguePanel = s.get("dialogue")
		await _click(dlg.confront_btn, "confront")
		await _wait(0.6)
		var modal: PickModal = s.get("confront_modal")
		if modal.visible:
			modal.select(0, lie)
			modal.select(1, clue)
			_shot("confront_" + npc)
			await _click(modal.confirm_btn, "confront confirm")
			await _wait(2.0)
			_shot("broken_" + npc)
		_note("confront", {"npc": npc, "lie": lie, "broken": lie in e.broken_lies})
		await _wait(2.0)
		if modal.visible:
			await _click(modal.cancel_btn, "confront cancel")
		if dlg.visible:
			await _click(dlg.close_btn, "dialogue close")
		await _wait(0.4)


func _court(s: Node) -> void:
	await _key(KEY_C)
	await _wait(1.0)
	var c: CourtScreen = s.get("court_screen")
	if not c.visible:
		_note("problem", {"what": "court did not open"})
		return
	_shot("court_open")
	var needed: Dictionary = {}
	for rule: Dictionary in c.court.trial.get("evidence_rules", []):
		if rule.has("needs_oath"):
			needed[str(rule["needs_oath"])] = true
	var witnesses: Array = c.get("_witness_ids")
	for w: String in needed:
		c.witness_dd.select(witnesses.find(w))
		c.call("_on_swear")
	for i in c.clue_dd.item_count:
		c.clue_dd.select(i)
		c.call("_on_present")
		await _wait(0.2)
	_shot("court_evidence")
	await _click(_button(c, "الحكم"), "court verdict button")
	await _wait(3.0)
	_shot("court_verdict")
	_note("court", {"log": c.log_label.text.left(200)})
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	if c.visible:
		c.close()


func _accuse(s: Node) -> bool:
	await _key(KEY_N)
	await _wait(1.0)
	var nb: Control = s.get("notebook")
	_shot("notebook_full")
	await _click(_button(nb, "اتهم") if _button(nb, "اتهم") != null else _button(nb, "اتّه"), "notebook accuse")
	await _wait(0.8)
	var modal: PickModal = s.get("accuse_modal")
	if not modal.visible:
		_note("problem", {"what": "accuse window did not open"})
		s.call("_open_accuse")
	var cd: Dictionary = GameState.engine.case_data
	modal.select(0, str(cd.get("culprit_id", "")))
	modal.select(1, str(cd.get("motive_id", "")))
	modal.call("_update_sentence")  # select() does not emit item_selected as a real pick does
	_shot("accuse")
	await _click(modal.confirm_btn, "accuse confirm")
	var card: Control = s.get("end_card")
	if not await _until(func() -> bool: return card.visible, 6.0, "end card"):
		_note("problem", {"what": "accusation refused: " + modal.result_label.text})
		return false
	await _wait(4.0)
	_shot("end_card")
	await _click(_button(card, "كمّل") if _button(card, "كمّل") != null else _buttons(card).back(), "end card continue")
	return true


func _hub(next_era: String) -> void:
	_set_phase("hub")
	if not await _until(func() -> bool: return _scene() is PortalHub, 10.0, "hub after case"):
		return
	await _wait(3.0)
	_shot("hub")
	if next_era == "":
		return
	var hub: PortalHub = _scene()
	var idx := ERAS.find(next_era)
	if idx < hub.era_buttons.size():
		await _click(hub.era_buttons[idx], "hub: " + next_era)
	await _wait(0.8)
	_shot("travel")


func _finale() -> void:
	_set_phase("finale")
	if not (_scene() is PortalHub):
		return
	var hub: PortalHub = _scene()
	if hub.finale_button == null or not hub.finale_button.is_visible_in_tree():
		_note("problem", {"what": "no finale button in the hub after three cases"})
		return
	await _click(hub.finale_button, "finale")
	if not await _until(func() -> bool: return _scene() is FinaleScreen, 10.0, "finale screen"):
		return
	var f: Node = _scene()
	for step in 14:
		await _wait(3.0)
		if not (_scene() is FinaleScreen):
			break
		_shot("step")
		var list: Array[Button] = []
		for b: Button in _buttons(f):
			if not b.disabled:
				list.append(b)
		if list.is_empty():
			continue
		await _click(list[0], "finale: " + list[0].text.left(30))
	if not await _until(func() -> bool: return _scene() is PortalHub, 10.0, "hub after finale"):
		return
	await _wait(2.0)
	_shot("hub_after")
