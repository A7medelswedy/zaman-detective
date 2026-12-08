extends GutTest
## V17.4 fault injection, the parts a unit test can prove: a slow remote never holds the player past the
## deadline and is then skipped for a while; a mock-only backend counts as offline; damaged save, prefs
## and audio files load what is sane and never stop the game. The full table is tools/qa/chaos.ps1.

const SAVE_KEYS := ["fragments", "traces", "items", "minigames", "board", "codex", "rumors", "side_cases",
	"case_board", "npc_brain", "timeline", "offline_mode", "visited_eras", "echo_flags", "ending_id"]

var _backup := {}


func before_all() -> void:
	for p: String in [GameState.slot_path(1), Prefs.PATH]:
		if FileAccess.file_exists(p):
			_backup[p] = FileAccess.get_file_as_bytes(p)


func after_all() -> void:
	for p: String in [GameState.slot_path(1), Prefs.PATH]:
		if _backup.has(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_buffer(_backup[p])
			f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	GameState.fragments.clear()
	GameState.traces.clear()
	GameState.visited_eras.clear()
	GameState.timeline.clear()
	GameState.timeline_manager = Timeline.new()
	GameState.prefs = Prefs.new()
	GameState.online = true
	GameState.offline_mode = false


func _router() -> AIRouter:
	GameState.load_era("pharaonic")
	GameState.online = true
	GameState.offline_mode = false
	return AIRouter.new(OfflineBank.load_for_era("pharaonic"))


func test_slow_remote_is_cut_at_the_deadline_then_skipped() -> void:
	var r := _router()
	r.deadline_s = 0.3
	var calls := [0]
	r.remote = func(_n: String, _t: String) -> Dictionary:
		calls[0] += 1
		await get_tree().create_timer(2.0).timeout
		return {"say": "متأخر", "revealed_fact_ids": [], "used_lie_ids": [], "source": "gemini"}
	var t0 := Time.get_ticks_msec()
	var res: Dictionary = await r.talk("meryt", "إيه اللي حصل؟")
	assert_lt(Time.get_ticks_msec() - t0, 1500, "the player waits at most the deadline")
	assert_eq(str(res.get("source", "")), "offline", "the bank answered")
	assert_ne(str(res.get("say", "")), "متأخر", "the late reply is never shown")
	assert_eq(str(r.last_trace.get("offline_reason", "")), "deadline")
	GameState.online = true  # /health answers fast again...
	var res2: Dictionary = await r.talk("meryt", "شفت حد غريب؟")
	assert_eq(calls[0], 1, "...but the slow remote is not asked again during the cooldown")
	assert_eq(str(res2.get("source", "")), "offline")
	assert_eq(str(r.last_trace.get("offline_reason", "")), "slow_cooldown")


func test_fast_remote_is_untouched_by_the_deadline() -> void:
	var r := _router()
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "أهلا يا غريب.", "revealed_fact_ids": [], "used_lie_ids": [], "source": "gemini"}
	var res: Dictionary = await r.talk("meryt", "صباح الخير")
	assert_eq(str(res.get("source", "")), "online")


func test_mock_only_backend_counts_as_offline() -> void:
	assert_false(AIClient.health_usable({"status": "ok", "chain": ["mock"]}))
	assert_true(AIClient.health_usable({"status": "ok", "chain": ["gemini", "local"]}))
	assert_true(AIClient.health_usable({"status": "ok", "chain": ["local"]}))
	assert_false(AIClient.health_usable(null))
	assert_false(AIClient.health_usable({"status": "down"}))


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_damaged_save_files_never_stop_the_game() -> void:
	var path := GameState.slot_path(1)
	var bad_values := ["5", "\"x\"", "[1, null]", "{\"a\": 1}", "null", "true"]
	for v: String in bad_values:
		var parts: Array = []
		for k: String in SAVE_KEYS:
			parts.append("\"%s\": %s" % [k, v])
		_write(path, "{%s}" % ", ".join(parts))
		GameState.load_game()
		assert_true(GameState.fragments is Array, "fragments stays an array for " + v)
		assert_true(GameState.slot_summary(1).begins_with("خانة 1"), "slot summary for " + v)
	for junk: String in ["{\"fragments\": [\"pharaonic\"], \"traces\": [", "", "not json at all"]:
		_write(path, junk)
		GameState.load_game()
		assert_true(GameState.slot_summary(1).begins_with("خانة 1"))
	_write(path, "{\"fragments\": [\"pharaonic\", 7, null], \"timeline\": [3, {\"era\": \"pharaonic\"}]}")
	GameState.load_game()
	assert_eq(GameState.fragments, ["pharaonic"] as Array[String], "the sane part of a save survives")
	assert_eq(GameState.timeline.size(), 1)


func test_damaged_prefs_fall_back_to_defaults() -> void:
	_write(Prefs.PATH, "{\"difficulty\": 3, \"text_scale\": [], \"tutorial_done\": \"no\", \"guard_inspector\": {}}")
	var p := Prefs.new()
	p.load_from()
	assert_eq(p.difficulty, "detective")
	assert_eq(p.text_scale, 1.0)
	assert_false(p.tutorial_done)
	assert_false(p.guard_inspector)


func test_damaged_audio_settings_keep_defaults() -> void:
	var tmp := "user://test_audio_chaos.json"
	_write(tmp, "{\"music\": \"loud\", \"sfx\": [], \"voice\": 0.4, \"muted\": 1, \"subtitles\": \"y\"}")
	var old_path: String = Sound.cfg_path
	var old := [Sound.music_volume, Sound.sfx_volume, Sound.voice_volume, Sound.muted, Sound.subtitles]
	Sound.cfg_path = tmp
	Sound._load_cfg()
	assert_eq(Sound.music_volume, old[0], "bad music value keeps the current one")
	assert_eq(Sound.voice_volume, 0.4, "good values still load")
	assert_false(Sound.muted, "a number is not a bool")
	Sound.cfg_path = old_path
	Sound.music_volume = old[0]
	Sound.sfx_volume = old[1]
	Sound.voice_volume = old[2]
	Sound.muted = old[3]
	Sound.subtitles = old[4]
	DirAccess.remove_absolute(tmp)
