extends GutTest
## V14.2: the game must not go silent. Named zz so its real-time waits run after the UI tests.

const TEST_CFG := "user://audio_test.json"


func before_all() -> void:
	Sound.cfg_path = TEST_CFG
	Sound.muted = false


func after_all() -> void:
	Sound.stop_music()
	Sound.stop_ambience()
	DirAccess.remove_absolute(TEST_CFG)
	Sound.cfg_path = Sound.CFG_PATH
	Sound._load_cfg()
	Sound._apply()


func _assert_audible(where: String) -> void:
	assert_true(Sound._music.playing, where + ": music playing")
	for i in AudioServer.bus_count:
		assert_false(AudioServer.is_bus_mute(i), where + ": bus muted")


func test_title_and_intro_are_not_silent() -> void:
	Sound.stop_music()
	add_child_autofree(TitleScreen.new())
	_assert_audible("title")
	Sound.stop_music()
	add_child_autofree(ClockRoomIntro.new())
	await wait_seconds(0.2)
	_assert_audible("intro")


func test_quick_track_changes_do_not_end_in_silence() -> void:
	var was: bool = Sound.muted
	var vol: float = Sound.music_volume
	Sound.muted = false
	Sound.music_volume = 0.6  # the default: the player's own saved slider must not decide this test
	Sound.play_music("prehistoric")
	Sound.play_music("pharaonic")
	await wait_seconds(0.3)
	Sound.play_music("fatimid")
	await wait_seconds(Sound.FADE_SECS + 0.4)
	_assert_audible("after quick travel")
	assert_gt(Sound._music.volume_db, -20.0)
	Sound.muted = was
	Sound.music_volume = vol


func test_returning_ambience_layer_survives_old_fade_out() -> void:
	Sound.play_ambience("fatimid")
	Sound.play_ambience("hub")
	Sound.play_ambience("fatimid")
	Sound.play_location_ambience("prehistoric", "cave")
	Sound.play_location_ambience("prehistoric", "cave")
	await wait_seconds(Sound.FADE_SECS + 0.4)
	for id in ["river", "wind", "fire"]:
		assert_true((Sound._amb[id] as AudioStreamPlayer).playing, id)


func test_debug_line_reports_state() -> void:
	assert_string_contains(Sound.debug_line(), "playing")
	assert_string_contains(Sound.debug_line(), "Master")
