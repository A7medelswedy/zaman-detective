class_name JourneyMap
extends Control
## Journey / map screen (V2.2): the era's locations as nodes, lines for exits, click a neighbour to travel.

signal travel_requested(location_id: String)
signal closed

const SIZE_PX := Vector2(640, 360)
const NODE_SIZE := Vector2(104, 26)

var _wm: WorldMap
var _current: String = ""
var _slot_label: Label
var _hint: Label
var _nodes: Dictionary = {}  # id -> Button


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_slot_label = _label(Vector2(0, 8))
	_hint = _label(Vector2(0, 334))
	_hint.text = "اضغط على مكان مجاور للانتقال (كل انتقال بياخد وقت) — M أو Esc للإغلاق"
	_hint.add_theme_font_size_override("font_size", 11)


func _label(pos: Vector2) -> Label:
	var l := Label.new()
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(SIZE_PX.x, 22)
	add_child(l)
	return l


## Position of a location node on screen (uses the location's map_pos 0..1, else a ring layout).
static func node_center(wm: WorldMap, id: String) -> Vector2:
	var loc := wm.location(id)
	var mp: Array = loc.get("map_pos", [])
	if mp.size() == 2:
		return Vector2(60 + float(mp[0]) * (SIZE_PX.x - 120), 50 + float(mp[1]) * (SIZE_PX.y - 110))
	var i := wm.order.find(id)
	var a := TAU * float(i) / float(maxi(1, wm.order.size()))
	return SIZE_PX * 0.5 + Vector2(cos(a) * 200.0, sin(a) * 110.0)


func open(wm: WorldMap, current: String, slot_index: int) -> void:
	_wm = wm
	_current = current
	_slot_label.text = "%s — الوقت: %s" % [wm.name_ar(current), wm.slot_label(slot_index)]
	for b: Button in _nodes.values():
		b.queue_free()
	_nodes.clear()
	var near := wm.neighbors(current)
	for id: String in wm.order:
		var b := Button.new()
		b.text = wm.name_ar(id)
		b.size = NODE_SIZE
		b.position = node_center(wm, id) - NODE_SIZE * 0.5
		b.disabled = id != current and id not in near
		if id == current:
			b.text = "> " + b.text
			b.disabled = true
		b.pressed.connect(_on_node.bind(id))
		add_child(b)
		_nodes[id] = b
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


func _on_node(id: String) -> void:
	visible = false
	travel_requested.emit(id)


func _draw() -> void:
	if _wm == null:
		return
	for id: String in _wm.order:
		for to: String in _wm.neighbors(id):
			var hot := id == _current or to == _current
			draw_line(_center(id), _center(to), Color(0.9, 0.8, 0.5, 0.9 if hot else 0.3), 2.0 if hot else 1.0)


func _center(id: String) -> Vector2:
	return node_center(_wm, id)
