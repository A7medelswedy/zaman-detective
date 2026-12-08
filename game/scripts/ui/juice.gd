class_name Juice
extends RefCounted
## Small static "game feel" helpers: pop-in, screen shake, objection flash, clue popup.
## All are fire-and-forget tweens; they never block game logic.


## Scale/fade a Control in from slightly small (dialogue box open).
static func pop_in(c: Control) -> void:
	if not c.is_inside_tree():
		return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(0.92, 0.92)
	c.modulate.a = 0.0
	var t := c.create_tween().set_parallel(true)
	t.tween_property(c, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "modulate:a", 1.0, 0.12)


## Quick decaying shake of a Control's position.
static func shake(c: Control, strength: float = 6.0, dur: float = 0.3) -> void:
	if not c.is_inside_tree():
		return
	var base := c.position
	var t := c.create_tween()
	for i in 6:
		var k := 1.0 - float(i) / 6.0
		t.tween_property(c, "position", base + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k, dur / 7.0)
	t.tween_property(c, "position", base, dur / 7.0)


## White flash + big "اعتراض!" text, then fades out. Parent should be a CanvasLayer/Control.
static func objection(parent: Node, text: String = "اعتراض!") -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.8)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(flash)
	root.name = "ObjectionBanner"
	# Opaque red band with gold edges, slammed in with a punch-scale.
	var band := PanelContainer.new()
	band.name = "Band"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("a31515")
	sb.border_color = UIKit.GOLD
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(14)
	band.add_theme_stylebox_override("panel", sb)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_preset(Control.PRESET_CENTER)
	band.grow_horizontal = Control.GROW_DIRECTION_BOTH
	band.grow_vertical = Control.GROW_DIRECTION_BOTH
	band.rotation = deg_to_rad(-4.0)
	var lbl := UIKit.title_label(text)
	lbl.add_theme_font_size_override("font_size", 56)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color("5a0a0a"))
	lbl.add_theme_constant_override("outline_size", 6)
	band.add_child(lbl)
	root.add_child(band)
	parent.add_child(root)
	band.pivot_offset = band.size / 2.0
	band.scale = Vector2(2.0, 2.0)
	var t := root.create_tween()
	t.tween_property(band, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(flash, "color:a", 0.0, 0.25)
	t.tween_interval(0.6)
	t.tween_property(root, "modulate:a", 0.0, 0.3)
	t.tween_callback(root.queue_free)
	if parent is Control:
		shake(parent as Control, 5.0, 0.3)
	return root


## Slide-in popup "دليل جديد: ..." at the top; auto-removes.
static func clue_popup(parent: Node, text: String) -> Label:
	var lbl := Label.new()
	lbl.text = "دليل جديد: " + text
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.position = Vector2(180, -30)
	lbl.size = Vector2(280, 24)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(lbl)
	var t := lbl.create_tween()
	t.tween_property(lbl, "position:y", 40.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.0)
	t.tween_property(lbl, "modulate:a", 0.0, 0.4)
	t.tween_callback(lbl.queue_free)
	return lbl
