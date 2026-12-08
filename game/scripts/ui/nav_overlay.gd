class_name NavOverlay
extends CanvasLayer
## V9.2 navigation chrome for the 3D realm (V19: the compass strip was removed, it cluttered the
## top of the screen and told players little; the minimap arrow already shows the heading):
## a corner minimap with hover-to-name zone dots, and a full-screen big map on M (GTA-style).
## Pure UI: reads state from realm3d every frame, never changes anything.
## BigMap consumes M/Esc before era_scene sees them; fast travel stays one click away via
## fast_travel_requested, which era_scene wires to the journey map (time-cost travel).

signal fast_travel_requested

const FONT := preload("res://assets/fonts/Cairo.ttf")
const CARDINALS := [[0.0, "ش"], [90.0, "غ"], [180.0, "ج"], [270.0, "ق"]]  # yaw 0 = north (-z)

## Era identity: the chrome takes each era's accent so the UI itself signals where you are.
const ERA_ACCENT := {
	"pharaonic": ["c8a24a", "ffd45a", "d9a441"],   # gold / sun / sandstone
	"fatimid": ["4e9a8f", "c8f0e4", "7fc4b8"],      # Nile teal / brass
	"prehistoric": ["a8763e", "ffd9a0", "c8965a"],  # ochre / earth
}

var _yaw := 0.0
var _pos := Vector3.ZERO
var _marks: Array = []
var _zones: Dictionary = {}
var _names: Dictionary = {}
var _accent := Color("c8a24a")
var _bright := Color("ffd45a")
var _dot := Color("d9a441")
var _compass: CompassStrip
var _map: MiniMap
var _bigmap: BigMap
var _waypoint := ""


static func make(zones: Dictionary, names: Dictionary, era_id: String = "pharaonic") -> NavOverlay:
	var n := NavOverlay.new()
	n.layer = 49
	var pal: Array = ERA_ACCENT.get(era_id, ERA_ACCENT["pharaonic"])
	n._accent = Color(pal[0])
	n._bright = Color(pal[1])
	n._dot = Color(pal[2])
	n._zones = zones
	n._names = names
	n._compass = CompassStrip.new()
	n._compass.host = n
	n._compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	n._compass.offset_left = -130.0
	n._compass.offset_right = 130.0
	n._compass.offset_top = 32.0   # flush under the top bar, clear of the skyline
	n._compass.offset_bottom = 48.0
	n._compass.visible = false   # V19: no compass; kept only so old callers stay valid
	n.add_child(n._compass)
	n._map = MiniMap.new()
	n._map.host = n
	n._map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	n._map.offset_left = -126.0
	n._map.offset_right = -12.0
	n._map.offset_top = 34.0
	n._map.offset_bottom = 144.0
	n.add_child(n._map)
	n._bigmap = BigMap.new()
	n._bigmap.host = n
	n._bigmap.travel_pressed.connect(func() -> void:
		n._bigmap.visible = false
		n.fast_travel_requested.emit()
	)
	n.add_child(n._bigmap)
	if OS.get_environment("ZAMAN_DEBUG_HOVER") != "":  # dev/QA only: force a hovered zone for shots
		n._map._hover = OS.get_environment("ZAMAN_DEBUG_HOVER")
		n._bigmap._hover = n._map._hover
	if OS.get_environment("ZAMAN_DEBUG_BIGMAP") != "":  # dev/QA only: open the big map for shots
		n._bigmap.visible = true
	if OS.get_environment("ZAMAN_DEBUG_WAYPOINT") != "":  # dev/QA only: force a waypoint for shots
		n._waypoint = OS.get_environment("ZAMAN_DEBUG_WAYPOINT")
	return n


func set_waypoint(loc: String) -> void:
	if _waypoint == loc:
		_waypoint = ""
	elif _zones.has(loc):
		_waypoint = loc
	_map.queue_redraw()
	_compass.queue_redraw()
	if _bigmap.visible:
		_bigmap.queue_redraw()


func update_nav(yaw: float, pos: Vector3, marks: Array = []) -> void:
	_yaw = yaw
	_pos = pos
	_marks = marks
	if _waypoint != "" and _zones.has(_waypoint) and (_zones[_waypoint] as Vector3).distance_to(_pos) < 8.0:
		_waypoint = ""  # arrived: the marker dismisses itself
	_compass.queue_redraw()
	_map.queue_redraw()
	if _bigmap.visible:
		_bigmap.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var es := get_tree().current_scene
		if es != null and es.get("dialogue") != null and es.dialogue.visible:
			return  # a dialogue owns the keys right now
		if event.keycode == KEY_M:
			_bigmap.visible = not _bigmap.visible
			if _bigmap.visible:
				_bigmap.queue_redraw()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _bigmap.visible:
			_bigmap.visible = false
			get_viewport().set_input_as_handled()


class CompassStrip:
	extends Control
	var host: NavOverlay

	func _draw() -> void:
		var head := rad_to_deg(host._yaw)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.05, 0.03, 0.58))
		draw_rect(Rect2(Vector2.ZERO, size), Color(host._accent, 0.55), false, 1.0)
		for deg in range(0, 360, 15):
			var rel := wrapf(float(deg) - head + 180.0, 0.0, 360.0) - 180.0
			if absf(rel) > 55.0:
				continue
			var x := size.x * 0.5 + rel / 55.0 * (size.x * 0.5 - 8.0)
			var tall := deg % 45 == 0
			draw_line(Vector2(x, size.y - (4.0 if tall else 3.0)), Vector2(x, size.y - 1.0), Color("e8dcc0", 0.85), 1.2 if tall else 0.8)
		for c in host.CARDINALS:
			var rel2 := wrapf(float(c[0]) - head + 180.0, 0.0, 360.0) - 180.0
			if absf(rel2) > 55.0:
				continue
			var x2 := size.x * 0.5 + rel2 / 55.0 * (size.x * 0.5 - 8.0)
			draw_string(host.FONT, Vector2(x2 - 12.0, size.y - 5.0), str(c[1]), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 10, host._bright)
		if host._waypoint != "" and host._zones.has(host._waypoint):
			var t: Vector3 = host._zones[host._waypoint]
			var bdeg := rad_to_deg(atan2(t.x - host._pos.x, -(t.z - host._pos.z)))
			var rel3 := clampf(wrapf(bdeg - head + 180.0, 0.0, 360.0) - 180.0, -55.0, 55.0)  # off-view bearings stick to the edge, GTA-style
			var x3 := size.x * 0.5 + rel3 / 55.0 * (size.x * 0.5 - 8.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x3 - 3.5, 1.5), Vector2(x3 + 3.5, 1.5), Vector2(x3, 6.5)]), Color("ff9a3a"))
		draw_line(Vector2(size.x * 0.5, 1.5), Vector2(size.x * 0.5, 5.0), Color("ff6a4a"), 1.5)


class MiniMap:
	extends Control
	var host: NavOverlay
	var _hover := ""

	func _to_map(p: Vector3) -> Vector2:
		var m := Vector2((p.x / 130.0 + 0.5) * size.x, (p.z / 95.0 + 0.5) * size.y)
		return Vector2(clampf(m.x, 10.0, size.x - 10.0), clampf(m.y, 12.0, size.y - 8.0))

	func _zone_at(p: Vector2, radius: float) -> String:
		var best := ""
		var bd := radius
		for loc: String in host._zones:
			var d := _to_map(host._zones[loc]).distance_to(p)
			if d < bd:
				bd = d
				best = loc
		return best

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var h := _zone_at(event.position, 11.0)
			if h != _hover:
				_hover = h
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hover != "":
			_hover = ""
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.05, 0.03, 0.72))
		draw_rect(Rect2(Vector2.ZERO, size), host._accent, false, 1.0)
		draw_string(host.FONT, Vector2(size.x * 0.5 - 5.0, 11.0), "ش", HORIZONTAL_ALIGNMENT_CENTER, 10.0, 10, host._bright)
		var nearest := ""
		var best := 1e9
		for loc0: String in host._zones:
			var d0: float = (host._zones[loc0] as Vector3).distance_to(host._pos)
			if d0 < best:
				best = d0
				nearest = loc0
		for loc: String in host._zones:
			var m := _to_map(host._zones[loc])
			var is_hover := loc == _hover
			draw_circle(m, 3.2 if is_hover else 2.2, host._bright if is_hover else host._dot)
			draw_arc(m, 4.0, 0.0, TAU, 12, Color("f2e9d4", 0.45), 0.8)  # zones stay distinct from coin dots
			if is_hover:
				draw_arc(m, 5.5, 0.0, TAU, 16, host._bright, 1.2)
			# declutter: name only the nearest zone (or one you stand inside) — hover names any dot
			if is_hover or loc == nearest or loc == host._waypoint or (host._zones[loc] as Vector3).distance_to(host._pos) < 18.0:
				var label := str(host._names.get(loc, ""))
				var fsz := 10 if is_hover else 9
				var tw := host.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz).x
				draw_string(host.FONT, Vector2(clampf(m.x - tw * 0.5, 1.0, size.x - tw - 1.0), m.y - 4.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, host._bright if is_hover else Color("f2e9d4"))
		for mk: Dictionary in host._marks:
			var mp := _to_map(mk["pos"])
			match str(mk["c"]):
				"npc":
					draw_circle(mp, 2.2, Color("f2e9d4"))
					draw_arc(mp, 3.0, 0.0, TAU, 10, Color(0.05, 0.04, 0.03), 1.0)
				"coin":
					draw_circle(mp, 1.7, Color("ffd45a"))
				"clue":
					draw_circle(mp, 1.7, Color("7ad0ff"))
		if host._waypoint != "" and host._zones.has(host._waypoint):
			var wm := _to_map(host._zones[host._waypoint])
			draw_colored_polygon(PackedVector2Array([wm + Vector2(0, -5.5), wm + Vector2(3.8, 0), wm + Vector2(0, 5.5), wm + Vector2(-3.8, 0)]), Color("ff9a3a"))
			draw_colored_polygon(PackedVector2Array([wm + Vector2(0, -2.8), wm + Vector2(2.0, 0), wm + Vector2(0, 2.8), wm + Vector2(-2.0, 0)]), Color(0.07, 0.05, 0.03))
		var pm := _to_map(host._pos)
		var dir := Vector2(sin(host._yaw), -cos(host._yaw))
		var tip := pm + dir * 6.5
		var side := Vector2(-dir.y, dir.x) * 3.2
		draw_colored_polygon(PackedVector2Array([tip, pm - dir * 3.5 + side, pm - dir * 3.5 - side]), Color("ff8a5a"))
		draw_circle(pm, 1.4, Color.WHITE)


class BigMap:
	extends Control
	## Full-screen local map (M): every zone named at its true position, live marks and player
	## arrow, hover highlights a name. View-only like GTA — walking is the travel; the fast-travel
	## button hands over to the journey map (time-cost travel) via fast_travel_requested.
	signal travel_pressed

	var host: NavOverlay
	var _hover := ""

	func _init() -> void:
		visible = false
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var b := Button.new()
		b.text = "التنقل السريع"
		b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		b.offset_left = -60.0
		b.offset_right = 60.0
		b.offset_top = -48.0
		b.offset_bottom = -18.0
		b.pressed.connect(func() -> void: travel_pressed.emit())
		add_child(b)

	func _map_rect() -> Rect2:
		var vs := get_viewport_rect().size
		var w := minf(vs.x * 0.76, 980.0)
		var h := w * 95.0 / 130.0
		if h > vs.y * 0.68:
			h = vs.y * 0.68
			w = h * 130.0 / 95.0
		var o := (vs - Vector2(w, h)) * 0.5 + Vector2(0.0, 14.0)
		return Rect2(o, Vector2(w, h))

	func _to_map(p: Vector3, r: Rect2) -> Vector2:
		var m := r.position + Vector2((p.x / 130.0 + 0.5) * r.size.x, (p.z / 95.0 + 0.5) * r.size.y)
		return Vector2(clampf(m.x, r.position.x + 18.0, r.end.x - 18.0), clampf(m.y, r.position.y + 20.0, r.end.y - 14.0))

	func _zone_at(p: Vector2, radius: float) -> String:
		var r := _map_rect()
		var best := ""
		var bd := radius
		for loc: String in host._zones:
			var d := _to_map(host._zones[loc], r).distance_to(p)
			if d < bd:
				bd = d
				best = loc
		return best

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var h := _zone_at(event.position, 18.0)
			if h != _hover:
				_hover = h
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var z := _zone_at(event.position, 18.0)
			if z != "":
				host.set_waypoint(z)
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hover != "":
			_hover = ""
			queue_redraw()

	func _draw() -> void:
		var vs := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.04, 0.03, 0.92))
		var r := _map_rect()
		draw_string(host.FONT, Vector2(vs.x * 0.5, r.position.y - 34.0), "خريطة المنطقة", HORIZONTAL_ALIGNMENT_CENTER, 0.0, 22, host._bright)
		draw_string(host.FONT, Vector2(vs.x * 0.5, r.position.y - 12.0), "اضغط على منطقة لتحديد وجهتك (◆) — النقط البيضا أسماء الناس — M أو Esc للإغلاق", HORIZONTAL_ALIGNMENT_CENTER, 0.0, 12, Color("c9bda8"))
		draw_rect(r, Color(0.09, 0.07, 0.05, 0.85))
		draw_rect(r, host._accent, false, 2.0)
		draw_rect(r.grow(-4.0), Color(host._accent, 0.35), false, 1.0)
		draw_string(host.FONT, Vector2(r.position.x + r.size.x * 0.5 - 7.0, r.position.y + 16.0), "ش", HORIZONTAL_ALIGNMENT_CENTER, 14.0, 14, host._bright)
		for loc: String in host._zones:
			var m := _to_map(host._zones[loc], r)
			var is_hover := loc == _hover
			draw_circle(m, 6.0 if is_hover else 4.5, host._bright if is_hover else host._dot)
			draw_arc(m, 7.5, 0.0, TAU, 20, Color("f2e9d4", 0.5), 1.0)  # zones stay distinct from coin dots
			if is_hover:
				draw_arc(m, 9.5, 0.0, TAU, 24, host._bright, 1.6)
			var label := str(host._names.get(loc, ""))
			var fsz := 14 if is_hover else 12
			var tw := host.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz).x
			draw_string(host.FONT, Vector2(clampf(m.x - tw * 0.5, r.position.x + 2.0, r.end.x - tw - 2.0), m.y - 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, host._bright if is_hover else Color("f2e9d4"))
		for mk: Dictionary in host._marks:
			var mp := _to_map(mk["pos"], r)
			match str(mk["c"]):
				"npc":
					draw_circle(mp, 3.2, Color("f2e9d4"))
					draw_arc(mp, 4.4, 0.0, TAU, 14, Color(0.05, 0.04, 0.03), 1.2)
					var nm := str(mk.get("name", ""))
					if nm != "":
						var ntw := host.FONT.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11).x
						draw_string(host.FONT, Vector2(clampf(mp.x - ntw * 0.5, r.position.x + 2.0, r.end.x - ntw - 2.0), mp.y + 15.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("c9bda8"))
				"coin":
					draw_circle(mp, 3.0, Color("ffd45a"))
				"clue":
					draw_circle(mp, 3.0, Color("7ad0ff"))
		if host._waypoint != "" and host._zones.has(host._waypoint):
			var wm := _to_map(host._zones[host._waypoint], r)
			draw_colored_polygon(PackedVector2Array([wm + Vector2(0, -10.0), wm + Vector2(7.0, 0), wm + Vector2(0, 10.0), wm + Vector2(-7.0, 0)]), Color("ff9a3a"))
			draw_colored_polygon(PackedVector2Array([wm + Vector2(0, -5.0), wm + Vector2(3.5, 0), wm + Vector2(0, 5.0), wm + Vector2(-3.5, 0)]), Color(0.09, 0.07, 0.05))
		var pm := _to_map(host._pos, r)
		var dir := Vector2(sin(host._yaw), -cos(host._yaw))
		var tip := pm + dir * 12.0
		var side := Vector2(-dir.y, dir.x) * 6.0
		draw_colored_polygon(PackedVector2Array([tip, pm - dir * 6.5 + side, pm - dir * 6.5 - side]), Color("ff8a5a"))
		draw_circle(pm, 2.6, Color.WHITE)
		# legend, bottom-left of the panel
		var ly := r.end.y - 10.0
		var lx := r.position.x + 14.0
		draw_circle(Vector2(lx + 4.0, ly - 4.0), 2.6, Color("e8dcc0", 0.85))
		draw_string(host.FONT, Vector2(lx + 12.0, ly), "شخصيات", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("c9bda8"))
		draw_circle(Vector2(lx + 76.0, ly - 4.0), 3.0, Color("ffd45a"))
		draw_string(host.FONT, Vector2(lx + 84.0, ly), "عملات", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("c9bda8"))
		draw_circle(Vector2(lx + 136.0, ly - 4.0), 3.0, Color("7ad0ff"))
		draw_string(host.FONT, Vector2(lx + 144.0, ly), "أدلة", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("c9bda8"))
