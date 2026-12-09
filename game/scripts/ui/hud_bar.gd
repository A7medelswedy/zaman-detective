class_name HudBar
extends PanelContainer
## V23 HUD (owner: "ugly", redesigned): one clean RTL strip in three groups.
##   place block: place name (large, gold) over "slot time · time left" (small, muted)
##   era cases chip: "قضايا العصر" + count + thin progress bar (the B key lives in the tooltip only)
##   icon buttons: coins, clues, hint lamp, pause; equal size, count inside, meaning in the tooltip
## Arabic and numbers sit in separate Labels, so the bidi order can never jump.

signal pause_requested

const GOLD := Color("d9b45a")
const MUTED := Color("c9b99a")
const INK := Color("f3e7c9")

var _coins: Label
var _clues: Label
var _lamp: TextureRect
var _place: Label
var _when: Label
var _cases_box: Control
var _cases_n: Label
var _cases_bar: ProgressBar
var _last_clues: int = -1


func setup(time_label: Label) -> void:
	# the old one-line label stays in the tree (tests and logs read it) but is not shown
	if time_label.get_parent() != null:
		time_label.get_parent().remove_child(time_label)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	time_label.visible = false
	row.add_child(time_label)  # hidden: takes no space in the box
	# 1) place + time
	var place := VBoxContainer.new()
	place.add_theme_constant_override("separation", -2)
	_place = _text(11, GOLD)
	_when = _text(9, MUTED)
	place.add_child(_place)
	place.add_child(_when)
	row.add_child(place)
	row.add_child(_sep())
	# 2) era cases chip
	var chip := VBoxContainer.new()
	chip.add_theme_constant_override("separation", 1)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.tooltip_text = "قضايا العصر: لوحة القضايا (B)"
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	top.add_theme_constant_override("separation", 4)
	top.add_child(_text(9, MUTED, "قضايا العصر"))
	_cases_n = _num(9, INK)
	top.add_child(_cases_n)
	chip.add_child(top)
	_cases_bar = _bar(Color("c8a85a"))
	chip.add_child(_cases_bar)
	_cases_box = chip
	row.add_child(chip)
	var sep2 := _sep()
	row.add_child(sep2)
	chip.visibility_changed.connect(func() -> void: sep2.visible = chip.visible)
	# 3) icon buttons
	var icons := HBoxContainer.new()
	icons.layout_direction = Control.LAYOUT_DIRECTION_RTL
	icons.add_theme_constant_override("separation", 4)
	icons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icons)
	_coins = _counter(icons, "coin", "العملات: بتكسبها من الأسئلة الذكية وبتصرفها على التلميحات")
	_clues = _counter(icons, "clue", "الأدلة اللي معاك (الدفتر N)")
	var lamp_box := _square(icons, "تلميح: الخطوة الجاية (H)")
	_lamp = _icon("hint")
	lamp_box.add_child(_lamp)
	var pause_box := _square(icons, "القائمة (Esc)")
	var pause_btn := TextureButton.new()
	pause_btn.texture_normal = Icons.pixel_icon("pause")
	pause_btn.custom_minimum_size = Vector2(11, 11)
	pause_btn.ignore_texture_size = true
	pause_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.tooltip_text = "القائمة (Esc)"
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	pause_box.add_child(pause_btn)
	set_values(0, 0, true)
	set_cases(0, 0)
	position = Vector2(6, 4)  # the root stays LTR (an RTL root would mirror its position); the row inside is RTL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("17120d", 0.9)
	bar.border_color = Color("8a6a2c")
	bar.set_border_width_all(1)
	bar.set_corner_radius_all(6)
	bar.content_margin_left = 8
	bar.content_margin_right = 8
	bar.content_margin_top = 3
	bar.content_margin_bottom = 3
	bar.shadow_color = Color(0, 0, 0, 0.35)
	bar.shadow_size = 3
	add_theme_stylebox_override("panel", bar)


## Place name, and "slot time · time left" (Arabic; the clock digits are an LTR run inside it).
func set_place(place_name: String, when: String) -> void:
	_place.text = place_name
	_when.text = when
	reset_size()


## Era cases progress; hidden when the era has a single case.
func set_cases(done: int, total: int) -> void:
	_cases_box.visible = total >= 2
	_cases_n.text = "%d/%d" % [done, total]
	_cases_bar.max_value = maxi(1, total)
	_cases_bar.value = done
	reset_size()


func set_values(coins: int, clues: int, hint_ready: bool) -> void:
	_coins.text = str(coins)
	if clues > _last_clues and _last_clues >= 0 and is_inside_tree():
		sparkle()
	_last_clues = clues
	_clues.text = str(clues)
	_lamp.modulate = Color.WHITE if hint_ready else Color(0.4, 0.4, 0.4, 0.7)


## Clue-found sparkle: the counter pops (scale + gold flash) then settles. Skipped headless.
func sparkle() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_clues.pivot_offset = _clues.size / 2.0
	_clues.modulate = Color(1.0, 0.85, 0.3)
	_clues.scale = Vector2(1.6, 1.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_clues, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_clues, "modulate", Color.WHITE, 0.6)


func _text(px: int, col: Color, s: String = "") -> Label:
	var l := Label.new()
	l.text = s
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.language = "ar"
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT  # RTL layout: LEFT is the start (right) edge
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A number run: always left-to-right, never reordered by the Arabic around it.
func _num(px: int, col: Color) -> Label:
	var l := Label.new()
	l.text_direction = Control.TEXT_DIRECTION_LTR
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(52, 3)
	b.fill_mode = ProgressBar.FILL_END_TO_BEGIN  # fills from the right, like the Arabic it sits under
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("4a3b24")
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _sep() -> Control:
	var s := ColorRect.new()
	s.color = Color("8a6a2c", 0.6)
	s.custom_minimum_size = Vector2(1, 18)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Equal-size dark rounded square with a thin gold rim; returns the inner box.
func _square(row: Control, tip: String) -> HBoxContainer:
	var p := PanelContainer.new()
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.custom_minimum_size = Vector2(28, 20)  # one width for all four
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("241c12")
	sb.border_color = Color("b8964a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 3)
	p.add_child(h)
	row.add_child(p)
	return h


func _icon(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.pixel_icon(id)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # smooth downscale, never crunchy
	t.custom_minimum_size = Vector2(11, 11)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _counter(row: Control, id: String, tip: String) -> Label:
	var h := _square(row, tip)
	h.layout_direction = Control.LAYOUT_DIRECTION_LTR
	h.add_child(_icon(id))
	var l := _num(9, INK)
	l.custom_minimum_size = Vector2(8, 0)
	h.add_child(l)
	return l
