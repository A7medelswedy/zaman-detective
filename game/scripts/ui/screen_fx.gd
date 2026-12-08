class_name ScreenFX
extends RefCounted
## V8.6 game feel: fade transitions between locations, scene-entry title cards and the
## time-portal travel cinematic. All are fire-and-forget tweens on their own CanvasLayer,
## so they never block game logic (the mid-callback runs while the screen is covered).

const FADE_IN := 0.18
const FADE_OUT := 0.22
const LAYER := 90
const CARD_GROUP := "title_card"

## Tests only: build effects even when headless.
static var force := false


## Headless runs (tests, CI) skip all effects so logic stays synchronous and deterministic.
static func enabled() -> bool:
	return force or DisplayServer.get_name() != "headless"


static func _layer(host: Node) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = LAYER
	host.add_child(cl)
	return cl


static func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	return r


## Fade to black, run `mid` while covered, fade back. Used for moving between locations.
static func fade_through(host: Node, mid: Callable, hold: float = 0.05) -> void:
	if host == null or not host.is_inside_tree() or not enabled():
		mid.call()
		return
	var cl := _layer(host)
	var r := _rect(Color(0, 0, 0, 0))
	cl.add_child(r)
	var t := r.create_tween()
	t.tween_property(r, "color:a", 1.0, FADE_IN)
	t.tween_callback(mid)
	t.tween_interval(hold)
	t.tween_property(r, "color:a", 0.0, FADE_OUT)
	t.tween_callback(cl.queue_free)
	Sound.play_sfx("whoosh")


## "الجيزة، ٢٥٠٠ ق.م" style card: a dark band with a gold line and the title, fades itself out.
static func title_card(host: Node, title: String, subtitle: String = "", hold: float = 1.8) -> Control:
	if host == null or not host.is_inside_tree() or not enabled():
		return null
	dismiss_cards(host.get_tree())
	var cl := _layer(host)
	cl.add_to_group(CARD_GROUP)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)
	var band := _rect(Color(0, 0, 0, 0.72))
	band.anchor_top = 0.38
	band.anchor_bottom = 0.62
	band.offset_top = 0
	band.offset_bottom = 0
	root.add_child(band)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(box)
	var lbl := Label.new()
	lbl.text = title
	lbl.text_direction = Control.TEXT_DIRECTION_RTL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", UIKit.GOLD)
	box.add_child(lbl)
	if subtitle != "":
		var sub := Label.new()
		sub.text = subtitle
		sub.text_direction = Control.TEXT_DIRECTION_RTL
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		box.add_child(sub)
	root.modulate.a = 0.0
	var t := root.create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.4)
	t.tween_interval(hold)
	t.tween_property(root, "modulate:a", 0.0, 0.5)
	t.tween_callback(cl.queue_free)
	Sound.play_sfx("card")
	return root


static func dismiss_cards(tree: SceneTree) -> void:
	for cl in tree.get_nodes_in_group(CARD_GROUP):
		cl.remove_from_group(CARD_GROUP)
		cl.queue_free()


## Time-portal travel: white-blue flash, swirl spinning up, then black; `mid` runs when covered.
static func portal_travel(host: Node, mid: Callable, secs: float = 1.4) -> void:
	if host == null or not host.is_inside_tree() or not enabled():
		mid.call()
		return
	var cl := _layer(host)
	var bg := _rect(Color(0.02, 0.02, 0.08, 0))
	cl.add_child(bg)
	var swirl := PortalSwirl.new()
	swirl.set_anchors_preset(Control.PRESET_FULL_RECT)
	swirl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swirl.modulate.a = 0.0
	cl.add_child(swirl)
	var flash := _rect(Color(0.8, 0.9, 1, 0))
	cl.add_child(flash)
	var t := bg.create_tween()
	t.tween_property(bg, "color:a", 1.0, secs * 0.35)
	t.parallel().tween_property(swirl, "modulate:a", 1.0, secs * 0.35)
	t.tween_property(flash, "color:a", 1.0, secs * 0.15)
	t.tween_callback(mid)
	t.tween_property(flash, "color:a", 0.0, secs * 0.25)
	t.parallel().tween_property(swirl, "modulate:a", 0.0, secs * 0.25)
	t.tween_property(bg, "color:a", 0.0, secs * 0.25)
	t.tween_callback(cl.queue_free)
	Sound.play_sfx("portal")


## Opaque "opening the portal" card above every other layer; the caller frees it.
static func loading_card(host: Node) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 128
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var label := Label.new()
	label.text = "جارٍ فتح بوابة الزمن…"
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(label)
	host.add_child(cl)
	return cl


## Title text for an era's meta block: "year_label" if present, else its Arabic name.
static func era_card_text(meta: Dictionary) -> String:
	var y := str(meta.get("year_label", ""))
	return y if y != "" else str(meta.get("name_ar", ""))
