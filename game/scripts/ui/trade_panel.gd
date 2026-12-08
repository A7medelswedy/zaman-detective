class_name TradePanel
extends PanelContainer
## Trade with era vendors. The item catalogs (data/items/*.json) already define per-NPC
## stock and coin prices (sources kind "trade"); this panel is the UI that lets the player
## spend the coins they collect on evidence and tools. Coins come from ground pickups and
## gifts; bought items feed examine/clues/court like any other item.

signal closed
signal traded(message: String)

var _items: ItemEngine
var _npc := ""
var _title: Label
var _coins: Label
var _list: VBoxContainer


func _init() -> void:
	visible = false
	position = Vector2(60, 20)
	custom_minimum_size = Vector2(430, 280)
	add_theme_stylebox_override("panel", UIKit.panel_box(""))
	var v := VBoxContainer.new()
	add_child(v)
	_title = Label.new()
	_title.text_direction = Control.TEXT_DIRECTION_RTL
	v.add_child(_title)
	_coins = Label.new()
	_coins.text_direction = Control.TEXT_DIRECTION_RTL
	v.add_child(_coins)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(410, 180)
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.layout_direction = Control.LAYOUT_DIRECTION_RTL
	sc.add_child(_list)
	var close := Button.new()
	close.text = "قفل"
	close.pressed.connect(hide_panel)
	v.add_child(close)


func hide_panel() -> void:
	visible = false
	closed.emit()


func open_for(items: ItemEngine, npc_id: String, npc_name: String) -> void:
	_items = items
	_npc = npc_id
	_title.text = "تجارة مع %s" % npc_name
	_refresh()
	visible = true


func _refresh() -> void:
	_coins.text = "فلوسك: %d ف" % _items.coins
	for c: Node in _list.get_children():
		c.queue_free()
	for id: String in _items.ids_at("trade", _npc):
		var it := _items.item(id)
		var price := 1
		for s: Dictionary in _items.sources_of(id, "trade"):
			if str(s.get("where", "")) == _npc:
				price = int(s.get("price", 1))
		var b := Button.new()
		b.text = "%s — %d ف" % [str(it.get("name_ar", id)), price]
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if _items.has_item(id):
			b.text += "  (عندك)"
			b.disabled = true
		else:
			b.pressed.connect(_buy.bind(id))
		_list.add_child(b)


func _buy(id: String) -> void:
	var r := _items.buy(id, _npc)
	if bool(r.get("ok", false)):
		traded.emit("اشتريت: %s" % str(_items.item(id).get("name_ar", id)))
	elif str(r.get("reason", "")) == "coins":
		traded.emit("فلوسك مش كفاية.")
	else:
		traded.emit("مش متاح دلوقتي.")
	_refresh()
