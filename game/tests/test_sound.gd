extends GutTest


const TEST_CFG := "user://audio_test.json"


func before_all() -> void:
	Sound.cfg_path = TEST_CFG


func after_all() -> void:
	Sound.stop_music()
	Sound.stop_ambience()
	DirAccess.remove_absolute(TEST_CFG)
	Sound.cfg_path = Sound.CFG_PATH


func test_assets_exist() -> void:
	for id in ["prehistoric", "pharaonic", "fatimid", "hub"]:
		assert_true(ResourceLoader.exists("res://assets/audio/music_%s.wav" % id), id)
	for id in ["click", "blip", "clue", "correct", "wrong", "objection", "gavel"]:
		assert_true(ResourceLoader.exists("res://assets/audio/sfx_%s.wav" % id), id)


func test_mute_and_volume() -> void:
	var old_m: bool = Sound.muted
	var old_v: float = Sound.music_volume
	Sound.set_muted(true)
	assert_eq(Sound.effective_db(0.8), -80.0)
	Sound.set_muted(false)
	Sound.set_music_volume(2.0)
	assert_eq(Sound.music_volume, 1.0)
	Sound.play_music("hub")
	assert_eq(Sound.current_music, "hub")
	Sound.stop_music()
	Sound.set_muted(old_m)
	Sound.set_music_volume(old_v)


func test_ambience_assets_and_layers() -> void:
	for id in ["wind", "river", "fire", "lanterns", "crowd", "market"]:
		assert_true(ResourceLoader.exists("res://assets/audio/amb_%s.wav" % id), id)
	for era: String in Sound.AMBIENCE:
		for l: String in Sound.AMBIENCE[era]:
			assert_true(ResourceLoader.exists("res://assets/audio/amb_%s.wav" % l), l)
	Sound.play_ambience("fatimid")
	assert_eq(Sound.current_ambience.size(), 3)
	Sound.stop_ambience()


func test_voice_id_and_subtitles() -> void:
	assert_eq(Sound.voice_id(" مرحبا "), Sound.voice_id("مرحبا"))
	assert_true(Sound.voice_id("x").begins_with("voice_"))
	assert_false(Sound.play_voice("سطر بلا ملف صوتي"))  # no clip -> silent, no crash
	assert_true(Sound.wants_subtitle("سطر بلا ملف صوتي"))  # no audio -> always subtitle
	var old: bool = Sound.subtitles
	Sound.set_voice_volume(2.0)
	assert_eq(Sound.voice_volume, 1.0)
	Sound.set_subtitles(old)
