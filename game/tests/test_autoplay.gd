extends GutTest
## V13.2 automated playtest. Unlike test_playthrough.gd (which replays solution_path on the
## engine), this bot only does what a player can do: walk the exits, interact with what the
## scene really placed, click the suggested questions, confront from the notebook, argue in
## the court screen, accuse, press "continue", and go through the hub to the finale.

const ERAS := ["prehistoric", "pharaonic", "fatimid"]
const ROUNDS := 12

var _save_backup := {}
var _main: Main


func before_all() -> void:
	for slot in range(1, GameState.MAX_SLOTS + 1):
		var path := GameState.slot_path(slot)
		if FileAccess.file_exists(path):
			_save_backup[path] = FileAccess.get_file_as_string(path)
	Engine.time_scale = 20.0


func after_all() -> void:
	Engine.time_scale = 1.0
	for slot in range(1, GameState.MAX_SLOTS + 1):
		var path := GameState.slot_path(slot)
		if _save_backup.has(path):
			FileAccess.open(path, FileAccess.WRITE).store_string(_save_backup[path])
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_reset_state()


func _reset_state() -> void:
	GameState.fragments.clear()
	GameState.traces.clear()
	GameState.visited_eras.clear()
	GameState.timeline.clear()
	GameState.timeline_manager = Timeline.new()
	GameState.case_board.solved_ids.clear()
	GameState.brain = NpcBrain.new()
	GameState.ending_id = ""
	GameState.current_era = ""
	GameState.online = true
	GameState.offline_mode = false


func _new_scene(era: String) -> Node:
	GameState.load_era(era)
	var scene: Node = (load("res://scenes/eras/%s.tscn" % era) as PackedScene).instantiate()
	scene.era_id = era
	add_child_autofree(scene)
	return scene


## Walk the exits (shortest path) to `target`. False when there is no way there.
func _walk_to(scene: Node, target: String) -> bool:
	var wm: WorldMap = GameState.world_map
	var prev := {GameState.location: ""}
	var queue: Array[String] = [GameState.location]
	while not queue.is_empty():
		var here: String = queue.pop_front()
		for n in wm.neighbors(here):
			if not prev.has(n):
				prev[n] = here
				queue.append(n)
	if not prev.has(target):
		return false
	var path: Array[String] = []
	var step := target
	while step != GameState.location:
		path.push_front(step)
		step = prev[step]
	for loc in path:
		if scene._find_interactable("exit", loc) == null:
			return false
		scene._interact(scene._find_interactable("exit", loc))
	return GameState.location == target


func _confront_all(scene: Node) -> void:
	var e := GameState.engine
	for s: Dictionary in e.recorded_statements.duplicate():
		var lie_id := str(s["lie_id"])
		if lie_id in e.broken_lies:
			continue
		for cid in e.owned_clues.duplicate():
			if lie_id in e.get_clue(cid).get("contradicts", []):
				scene._open_confront(str(s["npc_id"]))
				scene._on_confront_confirmed([lie_id, cid])
				scene._close_open_panel()
				break


## One sweep: every location, every placed thing, every question.
func _sweep(scene: Node, questions: Array) -> void:
	for loc in GameState.world_map.order:
		if not _walk_to(scene, loc):
			continue
		var targets: Array = []
		for c: Node in scene.world.get_children():
			if c is Interactable and c.kind != "exit":
				targets.append([c.kind, c.target_id])
		for t: Array in targets:
			var it: Interactable = scene._find_interactable(t[0], t[1])
			if it == null:
				continue  # the clock moved this person elsewhere; a later sweep meets them
			scene._interact(it)
			if t[0] == "npc":
				for q: String in questions:
					await scene.router.talk(t[1], q)
				_confront_all(scene)
			scene._close_open_panel()
			scene._close_open_panel()
		_confront_all(scene)


func _missing(e: CaseEngine) -> Dictionary:
	var clues: Array = []
	for c: Dictionary in e.case_data.get("clues", []):
		if c["id"] not in e.owned_clues:
			clues.append(c["id"])
	var lies: Array = []
	for l: Dictionary in e.case_data.get("lies", []):
		if l["id"] not in e.broken_lies:
			lies.append(l["id"])
	return {"clues": clues, "lies": lies}


## Investigate until nothing new turns up. Returns the number of sweeps used.
func _investigate(scene: Node, questions: Array) -> int:
	var before := ""
	for i in ROUNDS:
		await _sweep(scene, questions)
		var e := GameState.engine
		var now := "%d/%d/%d/%s" % [e.owned_clues.size(), e.broken_lies.size(), e.recorded_statements.size(), str(e.unlocked_facts.size())]
		var m := _missing(e)
		if (m["clues"].is_empty() and m["lies"].is_empty()) or (now == before and i > 2):
			return i + 1
		before = now
	return ROUNDS


## What the case itself says is needed to win (side data may carry optional red herrings).
func _needed(e: CaseEngine) -> Dictionary:
	var clues: Array = []
	var lies: Array = []
	for step: Dictionary in e.case_data.get("solution_path", []):
		if step.has("clue"):
			clues.append(step["clue"])
		if step["op"] == "confront":
			lies.append(step["lie"])
	return {
		"clues": clues.filter(func(c: String) -> bool: return c not in e.owned_clues),
		"lies": lies.filter(func(l: String) -> bool: return l not in e.broken_lies),
	}


## Argue the whole trial through the court screen's own controls.
func _court(scene: Node) -> void:
	var cs: Node = scene.court_screen
	var e := GameState.engine
	if not cs.open_for(e, GameState.items):
		return
	var keys: int = cs._keys.size()
	for k in keys:
		for i in cs._witness_ids.size():
			cs.witness_dd.select(i)
			cs._on_swear()
		if cs.court.is_defense():
			for i in cs._exhibit_ids.size():
				cs.exhibit_dd.select(i)
				cs._on_object()
		else:
			for i in cs._clue_ids.size():
				cs.clue_dd.select(i)
				cs._on_present()
		for st: Dictionary in cs.court.statements():
			for c in st.get("contradicted_by", []):
				if str(c) in e.owned_clues:
					cs.statement_dd.select(cs._statement_ids.find(str(st["id"])))
					cs.clue_dd.select(cs._clue_ids.find(str(c)))
					cs._on_contradict()
					break
		var v: Dictionary = cs.court.verdict()
		var want := "acquitted" if cs.court.is_defense() else "convicted"
		assert_eq(v["outcome"], want, "%s %s: %s" % [e.case_data["id"], cs._keys[k], v])
		cs._on_verdict()
		if k + 1 < keys:
			cs._on_switch()
	cs.close()


func _play_case(scene: Node, case_id: String, questions: Array, label: String) -> void:
	scene._on_case_chosen(case_id)
	var e := GameState.engine
	assert_eq(GameState.case_board.active_id, case_id, "%s: case opens" % case_id)
	var sweeps := await _investigate(scene, questions)
	var need := _needed(e)
	var missing := _missing(e)
	gut.p("AUTOPLAY %s %s: sweeps=%d clock=%s clues=%d/%d lies=%d/%d missing=%s" % [
		label, case_id, sweeps, GameState.clock.clock_text(),
		e.owned_clues.size(), e.case_data.get("clues", []).size(),
		e.broken_lies.size(), e.case_data.get("lies", []).size(), str(missing)])
	assert_eq(need["clues"], [], "%s %s: needed clues reachable" % [label, case_id])
	assert_eq(need["lies"], [], "%s %s: needed lies breakable" % [label, case_id])
	_court(scene)
	var culprits: Array = e.case_data.get("npcs", []).map(func(n: Dictionary) -> String: return n["id"])
	assert_has(culprits, e.case_data["culprit_id"], case_id + ": culprit is selectable")
	assert_has(e.case_data.get("motive_options", []), e.case_data["motive_id"], case_id + ": motive is selectable")
	scene._open_accuse()
	scene._on_accuse_confirmed(["nobody", "nothing"])
	assert_false(e.solved, case_id + ": wrong accusation")
	scene._close_open_panel()
	scene._open_accuse()
	scene._on_accuse_confirmed([str(e.case_data["culprit_id"]), str(e.case_data["motive_id"])])
	assert_true(e.solved, case_id + ": solved")
	assert_true(scene.end_card.visible, case_id + ": end card")


func _run_era(era: String, label: String, prepare: Callable = Callable()) -> void:
	_reset_state()
	var scene := _new_scene(era)
	await wait_process_frames(2)
	if prepare.is_valid():
		prepare.call(scene)
	var questions: Array = scene.suggested_questions()
	# main case first, then the side cases in the order they unlock
	for case_id: String in GameState.case_board.case_ids():
		await _play_case(scene, case_id, questions, label)
		scene.end_card.visible = false
		scene._sync_freeze()


func test_every_case_with_suggested_questions_only() -> void:
	for era: String in ERAS:
		await _run_era(era, "offline")


## The clock runs to the last slot before the player does anything: nothing may become unreachable.
func test_every_case_for_a_late_player() -> void:
	var late := func(scene: Node) -> void:
		GameState.clock.spend_minutes(1440)
		GameState.deadline_missed = true
		scene._rebuild_location()
	for era: String in ERAS:
		await _run_era(era, "late", late)


## AI online but the model never volunteers anything: code still hands out testimony.
func test_every_case_with_a_mute_model() -> void:
	var mute := func(scene: Node) -> void:
		scene.router.remote = func(_n: String, _t: String) -> Dictionary:
			return {"say": "الله أعلم يا غريب.", "revealed_fact_ids": [], "used_lie_ids": [], "source": "mock"}
	for era: String in ERAS:
		await _run_era(era, "mute-model", mute)


## The network dies on the first question: the game goes offline by itself and stays solvable.
func test_every_case_when_the_backend_is_dead() -> void:
	var dead := func(scene: Node) -> void:
		scene.router.remote = func(_n: String, _t: String) -> Dictionary: return {}
	for era: String in ERAS:
		await _run_era(era, "backend-dead", dead)
		assert_false(GameState.online, era + ": switched to offline")


## The default 3D view must offer the same people and objects as the 2D rules for every case.
func test_3d_realm_places_every_case_target() -> void:
	for era: String in ERAS:
		_reset_state()
		GameState.load_era(era)
		var realm := Realm3D.new()
		add_child_autofree(realm)
		realm.build(era)
		for case_id: String in GameState.case_board.case_ids():
			for id: String in GameState.case_board.case_ids():
				GameState.case_board.mark_solved(id)  # unlock the chain
			GameState.case_board.open_case(GameState.engine, case_id)
			for slot_minutes: int in [360, 500, 700, 850, 1000]:
				GameState.clock.minutes = slot_minutes
				realm.rebuild_actors()
				var placed := {}
				for p: Dictionary in realm.points:
					placed["%s:%s" % [p["kind"], p["id"]]] = true
				var lost: Array = []
				for n: Dictionary in GameState.engine.case_data.get("npcs", []):
					if not placed.has("npc:%s" % n["id"]):
						lost.append(n["id"])
				for o: Dictionary in GameState.engine.objects:
					if not placed.has("object:%s" % o["id"]):
						lost.append(o["id"])
				assert_eq(lost, [], "%s %s at minute %d" % [era, case_id, slot_minutes])
				assert_eq(_unfocusable(realm), [], "%s %s minute %d: [E] can select everything" % [era, case_id, slot_minutes])


## 2D (the web default, and the 3D fallback) is the painted view: only hotspots are clickable,
## so every placed person, object and exit of every case at every time slot needs one.
func test_painted_2d_has_a_hotspot_for_everything() -> void:
	for era: String in ERAS:
		_reset_state()
		var scene := _new_scene(era)
		await wait_process_frames(2)
		for id: String in GameState.case_board.case_ids():
			GameState.case_board.mark_solved(id)  # unlock the chain
		var lost := {}
		var painted := 0
		for case_id: String in GameState.case_board.case_ids():
			GameState.case_board.open_case(GameState.engine, case_id)
			for slot_minutes: int in [360, 500, 700, 850, 1000]:
				for loc: String in GameState.world_map.order:
					GameState.clock.minutes = slot_minutes
					GameState.location = loc
					scene._rebuild_location()
					if not scene.illustrated:
						continue
					painted += 1
					var hot := {}
					for h in scene.illus.hotspots:
						hot["%s:%s" % [h.kind, h.target_id]] = true
					for c: Node in scene.world.get_children():
						if c is Interactable and not hot.has("%s:%s" % [c.kind, c.target_id]):
							lost["%s %s:%s" % [loc, c.kind, c.target_id]] = true
		gut.p("AUTOPLAY painted views checked %s: %d, missing %s" % [era, painted, str(lost.keys())])
		assert_gt(painted, 0, era + " has painted views")
		assert_eq(lost.keys(), [], era + ": no hotspot")


## 3D drops to 2D in the middle of a case; offline toggle on, so the model is never called.
func test_2d_fallback_mid_case_with_offline_toggle() -> void:
	for era: String in ERAS:
		var calls := [0]
		var prepare := func(scene: Node) -> void:
			GameState.offline_mode = true
			scene.router.remote = func(_n: String, _t: String) -> Dictionary:
				calls[0] += 1
				return {}
			scene.w3d = Realm3D.new()
			scene.add_child(scene.w3d)
			scene.w3d.build(scene.era_id)
			scene._fall_back_to_2d()
			Realm3D.fell_back = false
			assert_null(scene.w3d)
		await _run_era(era, "fallback+offline-toggle", prepare)
		assert_eq(calls[0], 0, era + ": offline toggle respected")


## Points the [E] key can never select: no walkable spot within reach where they are the nearest.
func _unfocusable(realm: Realm3D) -> Array:
	var out: Array = []
	for p: Dictionary in realm.points:
		var c := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
		var found := false
		for ix in range(-9, 10):
			for iz in range(-9, 10):
				var q := c + Vector2(ix, iz) * 0.3
				if found or q.distance_to(c) >= Realm3D.REACH or realm.walk.reachable(q, 0.3) != q:
					continue
				found = realm.points.all(func(o: Dictionary) -> bool:
					var at := Vector2((o["pos"] as Vector3).x, (o["pos"] as Vector3).z)
					return is_same(o, p) or q.distance_to(at) > q.distance_to(c))
		if not found:
			out.append("%s:%s" % [p["kind"], p["id"]])
	return out


## Title -> intro -> three eras -> hub between them -> finale -> back to the hub.
func test_whole_game_through_main() -> void:
	_reset_state()
	_main = Main.new()
	add_child_autofree(_main)
	assert_true(_main.current_scene is TitleScreen, "title")
	_main.current_scene.new_game.emit()
	await wait_process_frames(2)
	assert_true(_main.current_scene is ClockRoomIntro, "intro")
	_main.current_scene.finished.emit()
	for i in ERAS.size():
		var era: String = ERAS[i]
		await wait_process_frames(3)
		var scene: Node = _main.current_scene
		assert_eq(GameState.current_era, era)
		var npc_id: String = GameState.engine.case_data["npcs"][0]["id"]
		scene.dialogue.open_for(npc_id, npc_id)
		scene.dialogue.ask(str(scene.suggested_questions()[0]))
		await wait_seconds(2.0)
		assert_false(scene.last_reply.is_empty(), era + ": the dialogue panel gets a reply")
		scene._on_phone(npc_id)
		scene.dialogue.close()
		scene.show_hint()
		await _play_case(scene, GameState.case_board.main_id(), scene.suggested_questions(), "main-flow")
		assert_true(era in GameState.fragments, era + " fragment")
		scene._on_end_continue()
		await wait_seconds(4.0)  # scaled time: 1 s hand-off to the hub
		assert_true(_main.current_scene is PortalHub, era + " -> hub")
		var hub: PortalHub = _main.current_scene
		if i + 1 < ERAS.size():
			assert_eq(hub.available_eras, [ERAS[i + 1]] as Array[String])
			assert_false(hub.era_buttons[i + 1].disabled)
			hub.era_buttons[i + 1].pressed.emit()
			await wait_seconds(8.0)
	var last_hub: PortalHub = _main.current_scene
	assert_true(last_hub.finale_button.visible, "finale door")
	last_hub.finale_button.pressed.emit()
	await wait_process_frames(2)
	assert_true(_main.current_scene is FinaleScreen, "finale")
	var finale: FinaleScreen = _main.current_scene
	var chosen := ""
	for c: Dictionary in GameState.meta.finale_choices(GameState.mercy()):
		if bool(c.get("available", false)):
			chosen = finale.choose(str(c["id"]))
			break
	assert_ne(chosen, "", "an ending is reachable")
	finale.finished.emit(chosen)
	await wait_process_frames(2)
	assert_true(_main.current_scene is PortalHub, "back to hub")
	await wait_process_frames(2)
	(_main.current_scene as PortalHub).era_buttons[0].pressed.emit()
	await wait_seconds(8.0)
	assert_eq(GameState.current_era, "prehistoric", "replay after the finale")
	assert_false(GameState.engine.solved, "a replayed era starts unsolved")
	# "continue" from a fresh launch goes to the hub with the three fragments
	GameState.fragments.clear()
	GameState.load_game()
	assert_eq(GameState.fragments.size(), 3, "save keeps the fragments")
