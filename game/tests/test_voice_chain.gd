extends GutTest
## V17.3 live voice chain: each level is proven by switching the levels above it off; timing, breaker,
## cancellation, the Settings toggle and the guard (a blocked reply is never spoken).

var played: Array = []
var _saved_offline: bool
var _saved_online: bool
var _saved_pref: bool


func before_each() -> void:
	played.clear()
	_saved_offline = GameState.offline_mode
	_saved_online = GameState.online
	_saved_pref = GameState.prefs.voice_replies
	GameState.offline_mode = false


func after_each() -> void:
	GameState.offline_mode = _saved_offline
	GameState.online = _saved_online
	GameState.prefs.voice_replies = _saved_pref


func _wav(secs: float = 0.3) -> AudioStream:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 24000
	var data := PackedByteArray()
	data.resize(int(secs * 24000) * 2)
	s.data = data
	return s


## A chain with fake levels. fetch_delay < 0 = the cloud answers nothing.
func _chain(clip: bool, fetch_delay: float, engine_ok: bool) -> VoiceChain:
	var v := VoiceChain.new()
	v.log_path = ""
	v.enabled_override = 1
	v.has_clip = func(_t: String) -> bool: return clip
	v.play_clip = func(t: String) -> bool:
		played.append(["clip", t])
		return true
	v.play_stream = func(_s: AudioStream, t: String) -> bool:
		played.append(["cloud", t])
		return true
	v.engine = func(t: String, _p: Dictionary) -> bool:
		if engine_ok:
			played.append(["engine", t])
		return engine_ok
	v.fetch = func(_n: String, _t: String, _p: Dictionary) -> Variant:
		if fetch_delay > 0.0:
			await get_tree().create_timer(fetch_delay).timeout
		return _wav() if fetch_delay >= 0.0 else null
	add_child_autofree(v)
	return v


func test_level1_clip_first() -> void:
	var v := _chain(true, 0.0, true)
	assert_eq(await v.speak_reply("oba", "أنا أوبا"), "clip")
	assert_eq(played, [["clip", "أنا أوبا"]])


func test_level2_cloud_when_clip_off() -> void:
	var v := _chain(true, 0.0, true)
	v.off["clip"] = true
	assert_eq(await v.speak_reply("oba", "سطر جديد"), "cloud")
	assert_eq(played, [["cloud", "سطر جديد"]])


func test_level3_engine_when_cloud_off() -> void:
	var v := _chain(false, 0.0, true)
	v.off["cloud"] = true
	assert_eq(await v.speak_reply("oba", "سطر"), "engine")


func test_level4_text_when_engine_off() -> void:
	var v := _chain(false, 0.0, true)
	v.off["cloud"] = true
	v.off["engine"] = true
	assert_eq(await v.speak_reply("oba", "سطر"), "text")
	assert_true(played.is_empty())


func test_cloud_failure_falls_to_engine_with_no_wait() -> void:
	var v := _chain(false, -1.0, true)
	var t0 := Time.get_ticks_msec()
	assert_eq(await v.speak_reply("oba", "سطر"), "engine")
	assert_lt(Time.get_ticks_msec() - t0, 300)


func test_slow_cloud_is_skipped_and_never_played_late() -> void:
	var v := _chain(false, 3.0, false)  # cloud takes 3 s, no device voice
	var t0 := Time.get_ticks_msec()
	assert_eq(await v.speak_reply("oba", "سطر بطيء"), "text")
	var waited := Time.get_ticks_msec() - t0
	assert_between(waited, 1900, 2600, "cloud gets CLOUD_WAIT, the chain stays inside the 2.5 s budget")
	await get_tree().create_timer(1.3).timeout  # the late answer arrives now
	assert_true(played.is_empty(), "a late voice is never played")
	# ...but it was cached, so the same line is instant next time
	t0 = Time.get_ticks_msec()
	assert_eq(await v.speak_reply("oba", "سطر بطيء"), "cloud")
	assert_lt(Time.get_ticks_msec() - t0, 100)


func test_breaker_skips_cloud_after_two_failures() -> void:
	var v := _chain(false, -1.0, true)
	var calls := [0]
	v.fetch = func(_n: String, _t: String, _p: Dictionary) -> Variant:
		calls[0] += 1
		return null
	for i in 3:
		await v.speak_reply("oba", "سطر %d" % i)
	assert_eq(calls[0], 2)
	assert_false(v.cloud_usable())


func test_new_question_cancels_pending_voice() -> void:
	var v := _chain(false, 0.5, true)
	var pending := [""]
	var run := func() -> void: pending[0] = await v.speak_reply("oba", "سطر")
	run.call()
	v.cancel()
	await get_tree().create_timer(0.7).timeout
	assert_eq(pending[0], "cancelled")
	assert_true(played.is_empty())


func test_settings_toggle_and_offline_mode() -> void:
	var v := _chain(true, 0.0, true)
	v.enabled_override = -1
	GameState.prefs.voice_replies = false
	assert_eq(await v.speak_reply("oba", "سطر"), "off")
	GameState.prefs.voice_replies = true
	GameState.offline_mode = true
	v.base_url = "https://ai.example.org"
	assert_false(v.cloud_usable(), "the offline toggle also stops cloud voice")
	v.base_url = "http://127.0.0.1:8000"
	assert_true(v.cloud_usable(), "V19: a backend on this machine (local Piper voice) still speaks offline")
	var p := Prefs.new()
	assert_true(p.voice_replies)
	p.from_dict({"voice_replies": false})
	assert_false(p.to_dict()["voice_replies"])


func test_every_npc_has_a_stable_voice_profile() -> void:
	var v := VoiceChain.new()
	v.log_path = ""
	add_child_autofree(v)
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		var bank := OfflineBank.load_for_era(era)
		for id: String in bank.data.get("npcs", {}):
			var p := v.profile(id)
			assert_true(p.has("edge") and p.has("gemini") and p.has("engine_pitch"), id)
			assert_eq(v.profile(id), p, "same identity every call")


func test_wav_bytes_become_a_stream() -> void:
	var bytes := PackedByteArray("RIFF".to_ascii_buffer())
	bytes.append_array(PackedByteArray([0, 0, 0, 0]))
	assert_null(VoiceChain.wav_stream(bytes))
	var f := FileAccess.open("user://voice_chain_test.wav", FileAccess.WRITE)
	var n := 4800
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + n * 2)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(24000)
	f.store_32(48000)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(n * 2)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	f.store_buffer(pcm)
	f.close()
	var s := VoiceChain.wav_stream(FileAccess.get_file_as_bytes("user://voice_chain_test.wav"))
	assert_not_null(s)
	assert_almost_eq(s.get_length(), 0.2, 0.01)


func test_blocked_reply_is_never_spoken() -> void:
	GameState.load_era("pharaonic")
	GameState.online = true
	var leak := ""
	for f: Dictionary in GameState.engine.case_data["facts"]:
		if f["id"] == "f_scribe_absent":
			leak = "بص: " + str(f["text"])
	var r := AIRouter.new(OfflineBank.load_for_era("pharaonic"))
	r.remote = func(_n: String, _t: String) -> Dictionary: return {"say": leak, "source": "gemini"}
	var res: Dictionary = await r.talk("senenmut", "كنت فين امبارح؟")
	var v := _chain(false, 0.0, true)
	await v.speak_reply("senenmut", str(res["say"]))  # exactly what era_scene speaks
	assert_eq(played.size(), 1)
	assert_ne(played[0][1], leak)
