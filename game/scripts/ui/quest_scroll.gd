class_name QuestScroll
extends PanelContainer
## V8.4 quest log drawn as a papyrus scroll: opaque, rolled dark ends, check marks per quest.

const INK := Color("3b2410")

var _rows: VBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", scroll_box())
	_rows = VBoxContainer.new()
	_rows.layout_direction = Control.LAYOUT_DIRECTION_RTL
	add_child(_rows)


## Opaque papyrus body with thick dark top/bottom edges that read as rolled ends.
static func scroll_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f3e2a9")
	sb.border_color = Color("7a5326")
	sb.set_border_width_all(1)
	sb.border_width_top = 6
	sb.border_width_bottom = 6
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	return sb


static func mark_for(done: bool) -> String:
	return "(تم) " if done else "• "


func show_quests(engine: CaseEngine) -> void:
	for c in _rows.get_children():
		c.queue_free()
	for q: Dictionary in QuestLog.build(engine):
		var l := Label.new()
		l.text = mark_for(bool(q["done"])) + str(q["text"])
		l.text_direction = Control.TEXT_DIRECTION_RTL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(215, 0)
		l.add_theme_color_override("font_color", Color("5a7a2c") if q["done"] else INK)
		_rows.add_child(l)
