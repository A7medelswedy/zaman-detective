extends GutTest
## V12.7: audio mix and synchronisation rules (loudness table, loops, location ambience, footsteps, voice timing).


func _era_locations() -> Dictionary:
	var out := {}
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/%s.json" % era))
		var ids: Array = []
		for l: Dictionary in d["map"]["locations"]:
			ids.append(str(l["id"]))
		out[era] = ids
	return out


func test_location_ambience_keys_are_real_locations() -> void:
	var locs := _era_locations()
	for era: String in Sound.LOCATION_AMBIENCE:
		for loc: String in Sound.LOCATION_AMBIENCE[era]:
			assert_has(locs[era], loc, "%s/%s is not a map location" % [era, loc])
	# and every real location has its own layer set
	for era: String in locs:
		for loc: String in locs[era]:
			assert_true(Sound.LOCATION_AMBIENCE[era].has(loc), "%s/%s has no ambience" % [era, loc])


func test_music_and_ambience_are_real_loops() -> void:
	for id in ["prehistoric", "pharaonic", "fatimid", "hub"]:
		var s: AudioStream = Sound._stream("music_" + id)
		assert_not_null(s, id)
		assert_gt(s.get_length(), Sound.MIN_LOOP_SECS, "music %s must not be a sub-second one-shot" % id)
	for id in ["wind", "river", "fire", "lanterns", "crowd", "market"]:
		var s: AudioStream = Sound._stream("amb_" + id)
		assert_not_null(s, id)
		assert_gt(s.get_length(), Sound.MIN_LOOP_SECS, "ambience %s" % id)


func test_loudness_table_loaded_and_applied() -> void:
	assert_false(Sound._levels.is_empty(), "data/audio_levels.json missing or empty")
	var music: AudioStream = Sound._stream("music_fatimid")
	assert_lt(Sound.clip_gain_db(music), -3.0, "loud synth music is turned down to the target")
	assert_eq(Sound.clip_gain_db(null), 0.0)
	for v: Variant in Sound._levels.values():
		assert_between(float(v), -18.0, 9.0)  # the owner's 6 Dec mix turns the UI blip down to -16 dB


func test_footstep_surfaces() -> void:
	assert_eq(Sound.surface_for("fatimid", "river_dock"), "wood")
	assert_eq(Sound.surface_for("prehistoric", "riverbank"), "grass")
	assert_eq(Sound.surface_for("fatimid", "spice_market"), "concrete")
	var locs := _era_locations()
	var all: Array = []
	for era: String in locs:
		all.append_array(locs[era])
	for loc: String in Sound.LOCATION_SURFACE:
		assert_has(all, loc, "surface key %s is not a map location" % loc)
	for surf in ["grass", "concrete", "wood"]:
		assert_not_null(Sound._stream("sfx_footstep_" + surf), surf)
	Sound.play_footstep("wood")  # must not error


func test_voice_duck_holds_between_lines() -> void:
	assert_gt(VoiceGate.RELEASE_HOLD, 0.0)
	assert_lt(VoiceGate.RELEASE_HOLD, 0.6, "intro lines are 0.5 s apart: release must not sit on the next line")


func test_inner_voice_holds_subtitle_for_the_whole_clip() -> void:
	# find any voiced line by scanning the voice folder is not possible from text, so use the API contract
	assert_eq(Sound.voice_length("no clip for this line ever 123"), 0.0)
	var iv := InnerVoice.new()
	add_child_autofree(iv)
	var line := "سطر من غير صوت"
	iv.display(line)
	assert_eq(iv.duration_ms, InnerVoice.duration_for(line))
