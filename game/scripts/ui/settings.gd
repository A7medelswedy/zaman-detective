class_name Settings
extends PanelContainer
## Settings panel with offline toggle, volume, etc.

signal closed
signal offline_mode_changed(enabled: bool)

var _diff_buttons: Dictionary = {}
var _quality_buttons := {}  # level -> Button (V24)


func _init() -> void:
	visible = false
	position = Vector2(100, 40)  # centred in the 640x360 viewport
	custom_minimum_size = Vector2(440, 290)
	size = Vector2(440, 290)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1b1611")
	sb.border_color = Color("c9a24a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(410, 0)
	scroll.add_child(v)

	# Title
	var title = Label.new()
	title.text = "الإعدادات"
	title.text_direction = Control.TEXT_DIRECTION_RTL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	v.add_child(title)

	v.add_child(HSeparator.new())

	# Offline toggle
	var offline_container = HBoxContainer.new()
	offline_container.alignment = BoxContainer.ALIGNMENT_CENTER
	offline_container.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(offline_container)

	var offline_label = Label.new()
	offline_label.text = "وضع عدم الاتصال (اللعب بدون إنترنت)"
	offline_label.text_direction = Control.TEXT_DIRECTION_RTL
	offline_label.add_theme_font_size_override("font_size", 12)
	offline_container.add_child(offline_label)

	var offline_check = CheckBox.new()
	offline_check.button_pressed = GameState.offline_mode
	offline_check.add_theme_font_size_override("font_size", 12)
	offline_check.toggled.connect(_on_offline_toggled)
	offline_container.add_child(offline_check)

	# Sound: mute + music/SFX volume
	var mute_check := CheckBox.new()
	mute_check.text = "كتم الصوت"
	mute_check.button_pressed = Sound.muted
	mute_check.toggled.connect(func(p: bool) -> void: Sound.set_muted(p))
	v.add_child(mute_check)
	_add_slider(v, "الموسيقى", Sound.music_volume, func(x: float) -> void: Sound.set_music_volume(x))
	_add_slider(
		v,
		"المؤثرات",
		Sound.sfx_volume,
		func(x: float) -> void:
			Sound.set_sfx_volume(x)
			Sound.play_sfx("click")
	)
	_add_slider(v, "الأجواء", Sound.ambience_volume, func(x: float) -> void: Sound.set_ambience_volume(x))
	_add_slider(v, "الصوت المنطوق", Sound.voice_volume, func(x: float) -> void: Sound.set_voice_volume(x))
	var sub_check := CheckBox.new()
	sub_check.text = "الترجمة النصية للصوت"
	sub_check.button_pressed = Sound.subtitles
	sub_check.toggled.connect(func(p: bool) -> void: Sound.set_subtitles(p))
	v.add_child(sub_check)
	# V16.1 "عين الحارس": shows how each AI reply was checked (for judges and the curious; off by default)
	var guard_check := CheckBox.new()
	guard_check.text = "عين الحارس: اعرض مين رد وإزاي اتراجع الرد (F2)"
	guard_check.button_pressed = GameState.prefs.guard_inspector
	guard_check.toggled.connect(func(p: bool) -> void:
		GameState.prefs.guard_inspector = p
		GameState.prefs.save())
	v.add_child(guard_check)
	# V17.3: every NPC reply is spoken (recorded clip, cloud voice, or the device voice); off = text only
	var reply_voice_check := CheckBox.new()
	reply_voice_check.text = "صوت الشخصيات في الحوار"
	reply_voice_check.button_pressed = GameState.prefs.voice_replies
	reply_voice_check.toggled.connect(func(p: bool) -> void:
		GameState.prefs.voice_replies = p
		GameState.prefs.save())
	v.add_child(reply_voice_check)

	# An unchecked box was invisible on the dark panel: give every toggle a bordered card.
	for box: CheckBox in [offline_check, mute_check, sub_check, guard_check, reply_voice_check]:
		for st in ["normal", "hover", "pressed"]:
			box.add_theme_stylebox_override(st, UIKit.button_box("hub", "normal" if st == "pressed" else st))

	# V4.3: difficulty + text size (accessibility)
	var diff_row := HBoxContainer.new()
	diff_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var diff_label := Label.new()
	diff_label.text = "الصعوبة"
	diff_row.add_child(diff_label)
	for d: String in Prefs.DIFFICULTIES:
		var b := Button.new()
		b.text = str(Prefs.DIFFICULTY_NAMES[d])
		b.toggle_mode = true
		b.button_pressed = GameState.prefs.difficulty == d
		b.pressed.connect(_set_difficulty.bind(d))
		diff_row.add_child(b)
		_diff_buttons[d] = b
	v.add_child(diff_row)
	var size_row := HBoxContainer.new()
	size_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var size_label := Label.new()
	size_label.text = "حجم الخط"
	size_row.add_child(size_label)
	for sc: float in Prefs.TEXT_SCALES:
		var b := Button.new()
		b.text = "%d%%" % roundi(sc * 100.0)
		b.pressed.connect(_set_text_scale.bind(sc))
		size_row.add_child(b)
	v.add_child(size_row)
	# V24 (owner: quality inside the 3D game): one graphics row, the same levels as F10, remembered
	var q_row := HBoxContainer.new()
	q_row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var q_label := Label.new()
	q_label.text = "الرسوميات"
	q_row.add_child(q_label)
	var q := QualityAuto.new()
	q.load_saved()
	var levels := [EraLook.LOW, EraLook.WEB] if OS.has_feature("web") else [EraLook.LOW, EraLook.WEB, EraLook.HIGH]
	for l: int in levels:
		var b := Button.new()
		b.text = ["خفيفة", "متوازنة", "عالية"][l]
		b.toggle_mode = true
		b.button_pressed = q.level == l
		b.pressed.connect(_set_quality.bind(l))
		q_row.add_child(b)
		_quality_buttons[l] = b
	v.add_child(q_row)

	# Online status indicator
	var status_label = Label.new()
	status_label.text = "الحالة: %s" % ["أونلاين" if GameState.online else "أوفلاين"]
	status_label.text_direction = Control.TEXT_DIRECTION_RTL
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.modulate = Color("4caf50") if GameState.online else Color("f44336")
	v.add_child(status_label)
	set_meta("status_label", status_label)

	v.add_child(HSeparator.new())

	# Close button
	var close_btn = Button.new()
	close_btn.text = "قفل"
	close_btn.text_direction = Control.TEXT_DIRECTION_RTL
	close_btn.custom_minimum_size = Vector2(200, 50)
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.pressed.connect(close)
	v.add_child(close_btn)


func _add_slider(parent: Control, label_text: String, value: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.layout_direction = Control.LAYOUT_DIRECTION_LTR  # volume grows to the right, like every media player
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(200, 20)
	s.value_changed.connect(cb)
	row.add_child(s)
	parent.add_child(row)


## V24: the player's graphics choice; applied to the running 3D world now and never overridden by the auto pick.
func _set_quality(l: int) -> void:
	for k: int in _quality_buttons:
		(_quality_buttons[k] as Button).button_pressed = k == l
	var r: Realm3D = null
	if is_inside_tree():
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			if n is Realm3D:
				r = n
				break
	if r != null:
		r._auto_quality = false
		r.quality.by_user = true
		r.apply_level(l, true)
		return
	var q := QualityAuto.new()
	q.load_saved()
	q.level = l
	q.by_user = true
	q.save()


func _set_difficulty(d: String) -> void:
	GameState.prefs.set_difficulty(d)
	GameState.prefs.save()
	for k: String in _diff_buttons:
		(_diff_buttons[k] as Button).button_pressed = k == d


func _set_text_scale(sc: float) -> void:
	GameState.prefs.set_text_scale(sc)
	GameState.prefs.save()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("apply_text_scale"):
		scene.apply_text_scale()


func _on_offline_toggled(pressed: bool) -> void:
	GameState.offline_mode = pressed
	offline_mode_changed.emit(pressed)
	var status_label := get_meta("status_label", null) as Label
	if status_label:
		status_label.text = "الحالة: %s" % ["أونلاين" if GameState.online else "أوفلاين"]
		# If forcing offline, show as offline
		if pressed:
			status_label.text = "الحالة: أوفلاين (مفروض)"
			status_label.modulate = Color("ff9800")


func close() -> void:
	visible = false
	closed.emit()


func open() -> void:
	visible = true
	# Update checkbox state
	for n in get_tree().get_nodes_in_group("settings_controls"):
		if n is CheckBox:
			n.button_pressed = GameState.offline_mode
			break


## Static helper
static func open_static(parent: Node = null) -> void:
	var s := Settings.new()
	if parent:
		parent.add_child(s)
	else:
		Engine.get_main_loop().get_tree().root.add_child(s)
	s.open()