extends GutTest
## V17.2: every line the game voices has a clip (edge-tts filled the gaps), and lines shown with a speaker
## label ("أمين الأرشيف: ...") find the clip recorded without the label.


func test_spoken_text_strips_speaker_label() -> void:
	assert_eq(Sound.spoken_text("أمين الأرشيف: اصحى يا محقق."), "اصحى يا محقق.")
	assert_eq(Sound.spoken_text("المزوّر: تعالى"), "تعالى")
	assert_eq(Sound.spoken_text("جملة من غير اسم."), "جملة من غير اسم.")


func test_clock_room_lines_are_voiced() -> void:
	for line in ClockRoomIntro.LINES:
		assert_true(Sound.has_voice(line), "no clip for: " + line)
		assert_gt(Sound.voice_length(line), 1.0)


func test_hub_archivist_lines_are_voiced() -> void:
	for f in 4:
		for line in PortalHub.archivist_text(f).split("\n"):
			if line.strip_edges() != "":
				assert_true(Sound.has_voice(line), "no clip for hub line (%d): %s" % [f, line])


func test_every_npc_has_greeting_and_threat_clip() -> void:
	for npc in ["tariq", "umm_hamdan", "ayyub", "hasan", "qadi_ibrahim", "nassim",
			"oba", "kabo", "senenmut", "khenti"]:
		for kind in ["g1", "t"]:
			var p := "%s%s_%s.ogg" % [NpcVoice.DIR, npc, kind]
			assert_true(ResourceLoader.exists(p), "missing " + p)
