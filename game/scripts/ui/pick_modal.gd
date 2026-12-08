class_name PickModal
extends PanelContainer
## Generic modal: a title, N labelled dropdowns, a result line, confirm + cancel.
## Used for both Confront (statement + clue) and Accuse (culprit + motive).

signal confirmed(ids: Array)
signal cancelled

var title_label: Label
var result_label: Label
var sentence_label: Label
var _sentence_fmt := ""
var dropdowns: Array[OptionButton] = []
var _ids: Array = []  # per dropdown: Array[String]
var _rows: VBoxContainer
var confirm_btn: Button
var cancel_btn: Button


func _init() -> void:
	visible = false
	position = Vector2(80, 50)
	custom_minimum_size = Vector2(480, 200)
	add_theme_stylebox_override("panel", UIKit.panel_box(""))  # opaque chrome: accusation text must never float over the scene
	var v := VBoxContainer.new()
	add_child(v)
	title_label = Label.new()
	title_label.text_direction = Control.TEXT_DIRECTION_RTL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_label)
	_rows = VBoxContainer.new()
	v.add_child(_rows)
	sentence_label = Label.new()
	sentence_label.text_direction = Control.TEXT_DIRECTION_RTL
	sentence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence_label.add_theme_color_override("font_color", Color("ffd98a"))
	v.add_child(sentence_label)
	result_label = Label.new()
	result_label.text_direction = Control.TEXT_DIRECTION_RTL
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(result_label)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(row)
	confirm_btn = Button.new()
	confirm_btn.text = "تأكيد"
	confirm_btn.pressed.connect(_on_confirm)
	row.add_child(confirm_btn)
	cancel_btn = Button.new()
	cancel_btn.text = "إلغاء"
	cancel_btn.pressed.connect(func() -> void:
		visible = false
		cancelled.emit())
	row.add_child(cancel_btn)


## fields: Array of {label: String, items: Array of {id, text}}.
## sentence_fmt (optional, Golden Idol style): a "%s ... %s" template shown live under the
## dropdowns; each dropdown gets a placeholder blank and confirm stays locked until every
## blank is filled — the player BUILDS the accusation sentence instead of picking twice.
func open(title: String, fields: Array, sentence_fmt: String = "") -> void:
	_sentence_fmt = sentence_fmt
	sentence_label.visible = sentence_fmt != ""
	sentence_label.text = ""
	title_label.text = title
	result_label.text = ""
	for c in _rows.get_children():
		c.queue_free()
	dropdowns.clear()
	_ids.clear()
	for f: Dictionary in fields:
		var row := HBoxContainer.new()
		row.layout_direction = Control.LAYOUT_DIRECTION_RTL
		var l := Label.new()
		l.text = str(f["label"])
		l.text_direction = Control.TEXT_DIRECTION_RTL
		row.add_child(l)
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.fit_to_longest_item = false  # a long clue must not push the window (and its buttons) off screen
		ob.clip_text = true
		ob.custom_minimum_size = Vector2(300, 0)
		var ids: Array[String] = []
		if _sentence_fmt != "":
			ob.add_item("— اختار —")
			ids.append("")
		for it: Dictionary in f["items"]:
			ob.add_item(str(it["text"]))
			ids.append(str(it["id"]))
		ob.item_selected.connect(func(_idx: int) -> void: _update_sentence())
		row.add_child(ob)
		_rows.add_child(row)
		dropdowns.append(ob)
		_ids.append(ids)
	_update_sentence()
	visible = true


func _update_sentence() -> void:
	var ok := dropdowns.size() > 0
	var parts: Array = []
	for i in dropdowns.size():
		var idx := dropdowns[i].selected
		var id: String = _ids[i][idx] if idx >= 0 else ""
		if _sentence_fmt != "" and id == "":
			ok = false
		parts.append(dropdowns[i].get_item_text(idx) if id != "" else "____")
	if _sentence_fmt != "":
		sentence_label.text = _sentence_fmt % parts
	confirm_btn.disabled = not ok


func select(field: int, id: String) -> void:
	dropdowns[field].select(_ids[field].find(id))


func show_result(text: String) -> void:
	result_label.text = text


func _on_confirm() -> void:
	var out: Array = []
	for i in dropdowns.size():
		var idx := dropdowns[i].selected
		out.append(_ids[i][idx] if idx >= 0 else "")
	confirmed.emit(out)
