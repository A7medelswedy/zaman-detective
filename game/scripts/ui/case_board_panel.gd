class_name CaseBoardPanel
extends Control
## V2 case board screen: every case of the current era as a card; click one to work on it.

signal case_chosen(case_id: String)
signal closed

var _title: Label
var _list: VBoxContainer
var _hint: Label


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var root := VBoxContainer.new()
	root.position = Vector2(40, 14)
	root.custom_minimum_size = Vector2(560, 330)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	_title = Label.new()
	_title.text = "لوحة القضايا"
	_title.text_direction = Control.TEXT_DIRECTION_RTL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color("ffd98a"))
	root.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	root.add_child(_list)
	_hint = Label.new()
	_hint.text = "اختار قضية تشتغل عليها بأي ترتيب. التقدم في كل قضية بيتحفظ — B أو Esc للإغلاق"
	_hint.text_direction = Control.TEXT_DIRECTION_RTL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 11)
	root.add_child(_hint)


func open(rows: Array, era_title: String = "") -> void:
	_title.text = "لوحة القضايا" if era_title == "" else "لوحة القضايا — %s" % era_title
	for c in _list.get_children():
		c.queue_free()
	for r: Dictionary in rows:
		_list.add_child(_card(r))
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _card(r: Dictionary) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(560, 74)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var locked := bool(r.get("locked", false))
	var status := "اتحلّت ✓" if bool(r["solved"]) else ("🔒 " + str(r.get("locked_hint", "مقفولة")) if locked else ("شغّال عليها" if bool(r["active"]) else "جديدة"))
	var tier := "المستوى 3 · السلسلة الكبرى" if bool(r.get("chained", false)) else ("المستوى 2 · القضية الكبيرة" if str(r.get("kind", "")) == "main" else "المستوى 1 · قضية سريعة")
	var lines: Array[String] = []
	lines.append("%s  [%s · %s]  —  %s" % [str(r["title"]), str(r["tag"]), tier, status])
	var prem := str(r["premise"])
	lines.append(prem if prem.length() <= 96 else prem.substr(0, 96).strip_edges() + "…")
	var foot := "الأدلة: %d من %d" % [int(r["clues_found"]), int(r["clues_total"])]
	if str(r["history_title"]) != "":
		foot += "   |   من التاريخ: %s" % str(r["history_title"])
	lines.append(foot)
	btn.text = "\n".join(lines)
	btn.text_direction = Control.TEXT_DIRECTION_RTL
	btn.add_theme_font_size_override("font_size", 11)
	var edge := Color("555555") if locked else (Color("6fbf73") if bool(r["solved"]) else (Color("ffd98a") if bool(r["active"]) else Color("8a7a55")))
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.13, 0.09, 0.95) if state != "hover" else Color(0.24, 0.19, 0.12, 0.98)
		sb.border_color = edge
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(8)
		btn.add_theme_stylebox_override(state, sb)
	var id := str(r["id"])
	btn.disabled = locked
	btn.pressed.connect(func() -> void:
		visible = false
		case_chosen.emit(id))
	return btn
