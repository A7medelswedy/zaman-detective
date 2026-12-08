extends Node
## Recording aid only (scenes/demo_flow.tscn, never in a shipped session): launches the REAL main scene and drives it
## like a first-time player: press "لعبة جديدة" on the title screen, read the Clock Room lines (waiting for each voiced
## line to finish), let the museum intro play with its full audio, click through the tour cards. Nothing is edited
## in the game itself; it only sends the same button presses and keys a person would.


func _ready() -> void:
	if OS.get_environment("ZAMAN_FLOW") == "tour":  # split capture: start in the first era, only handle the museum intro and tour cards
		var era: Node = load("res://scenes/eras/prehistoric.tscn").instantiate()
		add_child(era)
		call_deferred("_tour_only", era)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	call_deferred("_run", main)


func _tour_only(root: Node) -> void:
	var tour: Node = null
	while tour == null:
		await get_tree().process_frame
		tour = _find(root, "IntroTour")
	while is_instance_valid(tour) and tour._story_on:
		await get_tree().process_frame
	for i in 4:
		if not is_instance_valid(tour):
			break
		await _wait(4.0)
		if is_instance_valid(tour):
			await _key(KEY_ENTER)


func _wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func _find(node: Node, cls: String) -> Node:
	for c in node.get_children():
		if c.get_class() == cls or (c.get_script() != null and str(c.get_script().get_global_name()) == cls):
			return c
		var r := _find(c, cls)
		if r != null:
			return r
	return null


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _voice_len(text: String) -> float:
	var p := "res://assets/audio/voice/%s.wav" % Sound.voice_id(text)
	if ResourceLoader.exists(p):
		return (load(p) as AudioStream).get_length()
	return 3.0


func _run(main: Node) -> void:
	await _wait(3.5)  # title screen shows, music, like a person looking at it
	var title := _find(main, "TitleScreen")
	if title != null:
		await _wait(1.5)
		title.emit_signal("new_game")
	var clock: Node = null
	while clock == null:
		await get_tree().process_frame
		clock = _find(main, "ClockRoomIntro")
	await _wait(1.5)
	while is_instance_valid(clock) and clock.index < clock.LINES.size():
		var line: String = clock.current_line()
		await _wait(maxf(2.5, _voice_len(line)) + 1.2)
		if is_instance_valid(clock):
			clock.advance()
	# museum intro plays itself in the first era; wait for its story, then click the tour cards
	var tour: Node = null
	while tour == null:
		await get_tree().process_frame
		tour = _find(main, "IntroTour")
	while is_instance_valid(tour) and tour._story_on:
		await get_tree().process_frame
	for i in 4:
		if not is_instance_valid(tour):
			break
		await _wait(4.0)
		if is_instance_valid(tour):
			await _key(KEY_ENTER)
