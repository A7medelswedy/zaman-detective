extends GutTest


func test_intro_advances_and_finishes() -> void:
	var i := ClockRoomIntro.new()
	add_child_autofree(i)
	watch_signals(i)
	assert_ne(i.current_line(), "")
	for n in ClockRoomIntro.LINES.size():
		i.advance()
	assert_signal_emitted(i, "finished")


func test_skip() -> void:
	var i := ClockRoomIntro.new()
	add_child_autofree(i)
	watch_signals(i)
	i.skip_all()
	assert_signal_emitted(i, "finished")
