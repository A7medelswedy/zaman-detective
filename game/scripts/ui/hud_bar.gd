class_name HudBar
extends PanelContainer
## V8.4 HUD strip: location/time label (the clock dial icon), coin purse, clue counter, hint lamp.
## Chips sit in gold-rimmed pills; the pause button on the end opens the same menu as Esc.

signal pause_requested

var _coins: Label
var _clues: Label
var _lamp: TextureRect
var _last_clues: int = -1


func setup(time_label: Label) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	row.add_child(_icon("time"))
	if time_label.get_parent() != null:
		time_label.get_parent().remove_child(time_label)
	time_label.visible = true
	time_label.add_theme_font_size_override("font_size", 10)
	row.add_child(time_label)
	_coins = _chip(row, "coin")
	_clues = _chip(row, "clue")
	var lamp_box := _pill(row)
	_lamp = _icon("hint")
	lamp_box.add_child(_lamp)
	var pause_box := _pill(row)
	var pause_btn := TextureButton.new()
	pause_btn.texture_normal = Icons.pixel_icon("pause")
	pause_btn.custom_minimum_size = Vector2(13, 13)
	pause_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.tooltip_text = "القائمة (Esc)"
	pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	pause_box.add_child(pause_btn)
	set_values(0, 0, true)
	position = Vector2.ZERO
	custom_minimum_size = Vector2(0, 20)
	var bar: StyleBoxFlat = UIKit.panel_box("", false)
	bar.set_content_margin_all(2)
	bar.content_margin_left = 6
	bar.content_margin_right = 6
	add_theme_stylebox_override("panel", bar)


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


## Gold-rimmed dark pill; returns the inner box so callers can drop an icon or label in.
func _pill(row: Control) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("241c12")
	sb.border_color = Color("d9b45a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	row.add_child(p)
	return h


func _icon(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.pixel_icon(id)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # smooth downscale, never crunchy
	t.custom_minimum_size = Vector2(12, 12)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t


func _chip(row: Control, id: String) -> Label:
	var h := _pill(row)
	h.add_child(_icon(id))
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 10)
	l.custom_minimum_size = Vector2(18, 0)
	h.add_child(l)
	return l
