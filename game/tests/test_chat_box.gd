extends GutTest
## V19 chat box: three rows, docked to the bottom, fits 640x360 at 100% and 150% text size,
## long replies scroll instead of pushing the box off screen, and earlier lines move to history.

const VIEW := Vector2(640, 360)
const LONG := "أهلاً يا ضنايا. أنا أم حمدان، ودا بيت جدّي، وقف أصيل من أيام الخليفة، وكل الحارة تعرف كده. "


func _open(px: int) -> DialoguePanel:
	var d := DialoguePanel.new()
	add_child_autofree(d)
	d.theme = UIKit.compact_theme(px)
	d.open_for("umm_hamdan", "أم حمدان صاحبة المحل")
	d.set_suggestions(["إيه اللي حصل مع الصك؟", "كنت فين الليلة دي؟", "السلام عليكم"])
	d.show_reply(LONG.repeat(4))
	d.finish_typing()
	return d


func _inside(r: Rect2) -> bool:
	return r.position.x >= 0 and r.position.y >= 0 and r.end.x <= VIEW.x + 0.5 and r.end.y <= VIEW.y + 0.5


func test_fits_the_screen_at_every_text_size() -> void:
	for px in [10, 13, 15]:
		var d := _open(px)
		await wait_process_frames(3)
		var r := d.get_global_rect()
		assert_true(_inside(r), "px %d: box at %s" % [px, r])
		assert_lt(r.size.y, VIEW.y * 0.5, "px %d: the chat box never covers more than half the game" % px)
		assert_true(_inside(d.input.get_global_rect()), "px %d: input visible" % px)
		assert_true(_inside(d.send_btn.get_global_rect()), "px %d: send visible" % px)
		assert_false(d.input.get_global_rect().intersects(d.scroll.get_global_rect()), "px %d: transcript never covers the input" % px)


func test_long_reply_scrolls_and_history_keeps_the_last_line() -> void:
	var d := _open(10)
	await wait_process_frames(3)
	assert_gt(d.scroll.get_v_scroll_bar().max_value, d.scroll.size.y, "a long reply scrolls inside the box")
	watch_signals(d)
	d.ask("كنت فين؟")
	assert_signal_emitted(d, "player_said")
	assert_true(d.history.visible)
	assert_true(d.history.text.contains("إنت: كنت فين؟"))
	assert_true(d.history.text.contains("أم حمدان"), "the previous reply moved into the dim history")


func test_one_accent_button_per_era() -> void:
	var d := _open(10)
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		d.apply_accent(era)
		var sb := d.send_btn.get_theme_stylebox("normal") as StyleBoxFlat
		assert_eq(sb.bg_color, DialoguePanel.ACCENT[era])
	assert_true(d.phone_btn.flat and d.close_btn.flat, "secondary header actions are quiet icon-row buttons")
	var ob := d.confront_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(ob.border_color, DialoguePanel.ACCENT["fatimid"], "confront (the core mechanic) is outlined in the era accent")
	assert_eq(ob.bg_color.a, 0.0, "outlined, not filled: send stays the one filled button")


func test_suggestions_sit_in_their_own_row_and_the_greeting_shows() -> void:
	var d := _open(13)
	await wait_process_frames(3)
	assert_false(d.scroll.is_ancestor_of(d.chips), "suggestions are never cut inside the scrolling transcript")
	for c in d.chips.get_children():
		assert_true(_inside((c as Control).get_global_rect()), "every suggestion fully on screen: %s" % c.get_global_rect())
	var bank := {"npcs": {"oba": {"greet": ["أنا أوبا. اسأل عن الصيد."]}}}
	assert_eq(DialoguePanel.greeting_line(bank, "oba"), "أنا أوبا. اسأل عن الصيد.")
	assert_eq(DialoguePanel.greeting_line(bank, "nobody"), "")
