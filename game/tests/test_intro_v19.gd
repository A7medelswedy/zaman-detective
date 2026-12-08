extends GutTest
## V19 opening: the hooded figure writes on a tablet (nothing is stolen) and the portal tears.


func test_story_uses_the_new_opening_lines() -> void:
	var lines: Array[String] = []
	for l: Dictionary in IntroTour.STORY:
		lines.append(str(l["t"]))
	assert_true(lines.has("في الأرشيف، الورق مش بيتحرق. الورق بيتعدّل."))
	assert_true(lines.has("وانت وقعت في النص."))
	for l: String in lines:
		assert_false(l.contains("يختفي بها"), "no theft in the opening")


func test_every_phase_draws() -> void:
	var s := IntroScene.new()
	s.size = Vector2(640, 360)
	add_child_autofree(s)
	for p in [0, 1, 2, 3, 4]:
		s.set_phase(p)
		await wait_process_frames(2)
	assert_eq(s.phase, 4)
