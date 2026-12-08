extends GutTest
## V14.3: every transient banner leaves by itself, one replaces the other, panels dismiss them.

var scene: Node


func before_each() -> void:
	GameState.load_era("prehistoric")
	GameState.tutorial = Tutorial.new()
	ScreenFX.force = true
	scene = load("res://scenes/eras/prehistoric.tscn").instantiate()
	scene.era_id = "prehistoric"
	add_child_autofree(scene)
	for c in scene.get_children():
		if c is IntroTour:
			c.free()
	await wait_process_frames(2)
	scene._dismiss_banners()
	await wait_process_frames(2)


func after_each() -> void:
	Engine.time_scale = 1.0
	ScreenFX.force = false


## Let `seconds` of game time pass quickly.
func _advance(seconds: float) -> void:
	Engine.time_scale = 20.0
	await get_tree().create_timer(seconds).timeout
	Engine.time_scale = 1.0
	await wait_process_frames(2)


func _count(group: String) -> int:
	return get_tree().get_nodes_in_group(group).size()


func test_toast_times_out_and_repeat_restarts_it() -> void:
	scene._toast("أ")
	await _advance(2.0)
	scene._toast("أ")
	await _advance(2.5)
	assert_true(scene.toast.visible, "same text again restarts the timeout")
	await _advance(2.0)
	assert_false(scene.toast.visible)


func test_tutorial_banner_leaves_but_step_stays() -> void:
	scene._tut_time = 0.0
	await wait_process_frames(2)
	assert_true(scene.tutorial_label.visible)
	var step := GameState.tutorial.index
	await _advance(scene.TUT_SHOW + 2.0)
	assert_false(scene.tutorial_label.visible)
	assert_eq(GameState.tutorial.index, step)


func test_inner_voice_replaces_and_times_out() -> void:
	InnerVoice.say("سطر أول", -1, -1, scene)
	InnerVoice.say("سطر تاني", -1, -1, scene)
	await wait_process_frames(2)
	assert_eq(_count(InnerVoice.GROUP), 1)
	await _advance(InnerVoice.MAX_MS / 1000.0 + 2.0)
	# only our lines: the era's own arrival line (a long voiced clip) may start during the wait
	var ours := get_tree().get_nodes_in_group(InnerVoice.GROUP).filter(
		func(n: Node) -> bool: return (n as InnerVoice)._label.text.contains("سطر"))
	assert_eq(ours.size(), 0)


func test_title_card_paper_flash_time_out() -> void:
	ScreenFX.title_card(scene, "عنوان")
	assert_eq(_count(ScreenFX.CARD_GROUP), 1)
	await _advance(4.0)
	assert_eq(_count(ScreenFX.CARD_GROUP), 0)
	var data: Dictionary = CaseEngine.load_era_file("res://data/eras/prehistoric.json")
	scene._show_paper(str(data["papers"][0]["id"]))
	assert_true(scene.paper_reader.visible)
	await _advance(11.0)
	assert_false(scene.paper_reader.visible)
	scene._on_w3d_flashback(str(data["flashbacks"][0]["id"]))
	assert_true(scene.flash_panel.visible)
	await _advance(8.0)
	assert_false(scene.flash_panel.visible)


func test_opening_a_panel_dismisses_everything() -> void:
	ScreenFX.title_card(scene, "عنوان")
	InnerVoice.say("سطر", -1, -1, scene)
	scene._toast("رسالة")
	scene.settings_panel.open()
	scene._sync_freeze()
	await wait_process_frames(2)
	assert_false(scene.toast.visible)
	assert_false(scene.tutorial_label.visible)
	assert_eq(_count(InnerVoice.GROUP), 0)
	assert_eq(_count(ScreenFX.CARD_GROUP), 0)


func test_bottom_hint_bars_never_overlap() -> void:
	scene.set_process(false)
	scene.prompt.text = "E — كلّم رئيس القبيلة    |    V — تجارة"
	scene.tutorial_label.text = "(١/٧)  اسأله: اكتب سؤال أو اختار من الأسئلة المقترحة. كل ردّ يتراجع بالكود قبل ما تشوفه   (T: تخطّي)"
	scene.prompt.visible = true
	scene.tutorial_label.visible = true
	await wait_process_frames(3)
	var top: Rect2 = scene.tutorial_label.get_global_rect()
	var bottom: Rect2 = scene.prompt.get_global_rect()
	assert_false(top.intersects(bottom), "%s %s" % [top, bottom])
	assert_true(bottom.end.y <= 360.0 and top.position.x >= 0.0 and top.end.x <= 640.0, "%s %s" % [top, bottom])


func test_name_tags_stay_out_of_hud() -> void:
	assert_true(Realm3D.in_hud_area(Vector2(560, 80)))
	assert_true(Realm3D.in_hud_area(Vector2(60, 60)))
	assert_false(Realm3D.in_hud_area(Vector2(320, 180)))
