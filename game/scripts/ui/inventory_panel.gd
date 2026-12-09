class_name InventoryPanel
extends PanelContainer
## V3.7 inventory: rarity-colored item list with tooltips, examine view, coins, and a tab
## to the Evidence Board (nodes draggable; links auto-drawn from data).

signal closed

var _items: ItemEngine
var _list: VBoxContainer
var _detail: RichTextLabel
var _coins: Label
var _skills: HBoxContainer
var _board: Control
var _board_model := EvidenceBoard.new()
var _selected: String = ""


func _init() -> void:
	visible = false
	position = Vector2(60, 20)
	custom_minimum_size = Vector2(520, 320)
	add_theme_stylebox_override("panel", UIKit.panel_box(""))
	var v := VBoxContainer.new()
	add_child(v)
	_coins = Label.new()
	_coins.text_direction = Control.TEXT_DIRECTION_RTL
	v.add_child(_coins)
	_skills = HBoxContainer.new()
	_skills.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(_skills)
	var body := HBoxContainer.new()
	v.add_child(body)
	var scroll := ScrollContainer.new()  # up to ~18 items per era; keep the panel height fixed
	scroll.custom_minimum_size = Vector2(200, 230)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(185, 230)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.text_direction = Control.TEXT_DIRECTION_RTL
	_detail.custom_minimum_size = Vector2(300, 230)
	body.add_child(_detail)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(500, 230)
	_board.visible = false
	v.add_child(_board)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(row)
	var tab := Button.new()
	tab.text = "لوحة الأدلة"
	tab.pressed.connect(_toggle_board)
	tab.visible = false  # V23: one evidence view only (the notebook's evidence web)
	row.add_child(tab)
	var quests := Button.new()
	quests.text = "المهام"
	quests.pressed.connect(_show_quests)
	quests.visible = false  # V23: one objective list only (the notebook scroll + the HUD card)
	row.add_child(quests)
	var close := Button.new()
	close.text = "قفل"
	close.pressed.connect(hide_panel)
	row.add_child(close)


func hide_panel() -> void:
	visible = false
	closed.emit()


func tooltip_for(items: ItemEngine, id: String) -> String:
	var it := items.item(id)
	return "%s\n[%s]  قيمة: %d\n%s" % [it.get("name_ar", id), it.get("rarity", ""), int(it.get("value", 0)), it.get("desc_ar", "")]


## Opaque item card: dark fill, rarity-coloured border and a soft rarity glow (shadow).
static func card_style(rarity: Color, strong: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.13, 0.10, 0.07, 1.0)
	s.set_border_width_all(2)
	s.border_color = rarity
	s.set_corner_radius_all(4)
	s.shadow_color = Color(rarity, 0.55 if strong else 0.3)
	s.shadow_size = 6 if strong else 3
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


func refresh(items: ItemEngine) -> void:
	_items = items
	_coins.add_theme_color_override("font_color", Color("d9b45a"))
	_coins.text = "%s: %d" % [str(items.currency.get("name_ar", "عملة")), items.coins]
	for c in _skills.get_children():
		c.queue_free()
	for sid: String in Skills.earned():
		var def: Dictionary = Skills.DEFS.get(sid, {})
		var chip := Button.new()
		chip.text = str(def.get("name", sid))
		chip.tooltip_text = str(def.get("desc", ""))
		var tex := Icons.vector_icon(str(def.get("icon", "")))
		if tex != null:
			chip.icon = tex
			chip.expand_icon = true
			chip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			chip.add_theme_constant_override("icon_max_width", 22)
		chip.disabled = true   # read-only badge, not an action
		_skills.add_child(chip)
	for c in _list.get_children():
		c.queue_free()
	for id in items.inventory:
		var b := Button.new()
		var label := str(items.item(id).get("name_ar", id))
		if items.item(id).get("type", "") == "tool":
			label += " (%d)" % int(items.uses_left.get(id, 0))
		b.text = label
		b.icon = Icons.item_icon(id, items.rarity_color(id))
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_theme_constant_override("icon_max_width", 28)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.tooltip_text = tooltip_for(items, id)
		b.add_theme_color_override("font_color", items.rarity_color(id))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, card_style(items.rarity_color(id), st == "hover"))
		b.pressed.connect(_select.bind(id))
		_list.add_child(b)
	_detail.text = "" if _selected == "" or not items.has_item(_selected) else _detail_text(_selected)


func _select(id: String) -> void:
	_selected = id
	_detail.text = _detail_text(id)


func _detail_text(id: String) -> String:
	var ex := _items.examine(id)
	var col := _items.rarity_color(id).to_html(false)
	var t := "[color=#%s]%s[/color]\n%s" % [col, ex.get("name_ar", ""), ex.get("desc_ar", "")]
	if _items.detected_forged.has(id):
		t += "\n[b]مزوّر[/b] — مش هيتقبل في المحكمة"
	return t


func _toggle_board() -> void:
	_board.visible = not _board.visible
	_list.get_parent().visible = not _board.visible
	if _board.visible:
		_draw_board()


func _show_quests() -> void:
	_board.visible = false
	_list.get_parent().visible = true
	_detail.text = QuestLog.as_text(GameState.engine)


func _on_node_input(ev: InputEvent, id: String, b: Button) -> void:
	if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		b.position += ev.relative
		_board_model.move(id, b.position)
	elif ev is InputEventMouseButton and not ev.pressed:
		_draw_board()


func _draw_board() -> void:
	for c in _board.get_children():
		c.queue_free()
	var model := _board_model.build(GameState.engine, _items)
	var buttons := {}
	for n: Dictionary in model["nodes"]:
		var b := Button.new()
		b.text = str(n["label"]).left(24)
		b.tooltip_text = str(n["label"])
		b.position = n["pos"]
		b.gui_input.connect(_on_node_input.bind(n["id"], b))
		_board.add_child(b)
		buttons[n["id"]] = b
	for l: Dictionary in model["links"]:
		var line := Line2D.new()
		line.width = 2.0
		line.default_color = Color.LIME_GREEN if l["broken"] else Color.GRAY
		line.add_point(buttons[l["from"]].position + Vector2(60, 12))
		line.add_point(buttons[l["to"]].position + Vector2(60, 12))
		_board.add_child(line)


func toggle(items: ItemEngine) -> void:
	if visible:
		hide_panel()
	else:
		refresh(items)
		visible = true


func board_model() -> EvidenceBoard:
	return _board_model
