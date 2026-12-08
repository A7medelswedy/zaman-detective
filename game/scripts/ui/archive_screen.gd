class_name ArchiveScreen
extends PanelContainer
## V4.3 codex screen + save-slot picker (one panel, two sections).

signal closed
signal slot_load(slot: int)
signal slot_save(slot: int)

var codex: Codex
var codex_list: VBoxContainer
var slot_rows: VBoxContainer
var allow_save := false


func _init(p_codex: Codex = null, p_allow_save: bool = false) -> void:
	codex = p_codex if p_codex else Codex.new()
	allow_save = p_allow_save
	custom_minimum_size = Vector2(420, 300)
	position = Vector2(110, 30)
	var outer := VBoxContainer.new()
	add_child(outer)
	outer.add_child(_label("الأرشيف"))
	var scroll := ScrollContainer.new()  # long codex + slot list must stay reachable
	scroll.custom_minimum_size = Vector2(400, 230)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # labels wrap; never scroll sideways
	outer.add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)
	root.add_child(_label("القاموس"))
	codex_list = VBoxContainer.new()
	root.add_child(codex_list)
	root.add_child(_label("الحفظ"))
	slot_rows = VBoxContainer.new()
	root.add_child(slot_rows)
	var close := Button.new()  # pinned under the scroll so it never scrolls off
	close.text = "قفل"
	close.pressed.connect(func() -> void: closed.emit())
	outer.add_child(close)
	refresh()


func refresh() -> void:
	for c in codex_list.get_children():
		c.free()
	var vis := codex.visible_entries()
	if vis.is_empty():
		codex_list.add_child(_label("لسه ما اكتشفتش حاجة."))
	for e in vis:
		var src := Codex.source_of(str(e["id"]))
		var line := "%s: %s" % [e["title"], e["text"]]
		if src != "":
			line += "
  المصدر: %s" % src
		codex_list.add_child(_label(line))
	for c in slot_rows.get_children():
		c.free()
	for s in range(1, GameState.MAX_SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_child(_label(GameState.slot_summary(s)))
		var load_b := Button.new()
		load_b.text = "حمّل"
		load_b.disabled = not GameState.slot_exists(s)
		load_b.pressed.connect(func() -> void: slot_load.emit(s))
		row.add_child(load_b)
		if allow_save:
			var save_b := Button.new()
			save_b.text = "احفظ"
			save_b.pressed.connect(func() -> void: slot_save.emit(s))
			row.add_child(save_b)
		slot_rows.add_child(row)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	return l
