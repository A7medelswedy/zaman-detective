class_name IllustratedScene
extends CanvasLayer
## V8.3: full-screen painted location. A backdrop image plus NPC cut-outs, glowing object hotspots and
## clickable exit arrows, all placed from the yaml `view:` data (positions are 0..1 fractions of the screen).
## It only presents; the logic stays in EraScene (it maps hotspots back to the same Interactables).

signal activated(kind: String, target_id: String)
signal focus_changed(kind: String, target_id: String)

const SIZE := Vector2(640, 360)
const BACKDROP := "res://assets/art/generated/%s/backdrop_%s.png"

var root: Control
var hotspots: Array = []  # of IllustratedScene.Hotspot, ordered left to right
var focus_index: int = -1


## Backdrop texture for a location, or null when the image is missing (caller falls back to isometric).
static func backdrop_for(era_id: String, loc_id: String) -> Texture2D:
	var path := BACKDROP % [era_id, loc_id]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


## True if this location can be shown illustrated: it has `view:` data and its backdrop file exists.
static func can_show(era_id: String, loc: Dictionary) -> bool:
	var view: Dictionary = loc.get("view", {})
	if view.is_empty():
		return false
	var bid := str(view.get("backdrop", "")).trim_prefix("backdrop_")
	return backdrop_for(era_id, bid) != null


func _init() -> void:
	layer = -1


func clear() -> void:
	hotspots.clear()
	focus_index = -1
	if root:
		remove_child(root)
		root.free()
		root = null


## items: [{kind: npc|object|exit, id, name}]; view: the location's `view` dictionary.
func show_location(era_id: String, view: Dictionary, items: Array) -> void:
	clear()
	root = Control.new()
	root.size = SIZE
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var bg := TextureRect.new()
	bg.texture = backdrop_for(era_id, str(view.get("backdrop", "")).trim_prefix("backdrop_"))
	# EXPAND_IGNORE_SIZE+STRETCH_SCALE renders the texture unscaled (top-left texel crop) on
	# 4.7 Compatibility; KEEP_SIZE + explicit control scale is exact on every renderer.
	bg.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	var ts: Vector2 = bg.texture.get_size() if bg.texture != null else SIZE
	bg.scale = Vector2(SIZE.x / ts.x, SIZE.y / ts.y)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var groups := {"npc": "npcs", "object": "objects", "exit": "exits"}
	var placed: Array = []
	for it: Dictionary in items:
		var pos: Array = (view.get(groups[it["kind"]], {}) as Dictionary).get(it["id"], [])
		if pos.size() != 2:
			continue
		var h := Hotspot.new(str(it["kind"]), str(it["id"]), str(it["name"]))
		h.position = Vector2(float(pos[0]) * SIZE.x, float(pos[1]) * SIZE.y)
		h.pressed.connect(func() -> void: activated.emit(h.kind, h.target_id))
		h.mouse_entered.connect(func() -> void: set_focus(hotspots.find(h)))
		placed.append(h)
	_spread(placed)
	placed.sort_custom(func(a: Hotspot, b: Hotspot) -> bool: return a.position.x < b.position.x)
	# draw far-away figures first so nearer ones overlap them (y-sort)
	var by_y := placed.duplicate()
	by_y.sort_custom(func(a: Hotspot, b: Hotspot) -> bool: return a.position.y < b.position.y)
	for h: Hotspot in by_y:
		root.add_child(h)
	hotspots = placed


## Nudge figures/objects apart so portraits and name tags never overlap (the YAML positions are rough).
static func _spread(items: Array) -> void:
	var movers: Array = items.filter(func(h: Hotspot) -> bool: return h.kind != "exit")
	for _pass in 24:
		var moved := false
		for i in movers.size():
			for j in range(i + 1, movers.size()):
				var a: Hotspot = movers[i]
				var b: Hotspot = movers[j]
				var d := b.position - a.position
				if absf(d.x) >= 84.0 or absf(d.y) >= 62.0:
					continue
				moved = true
				var push := 6.0
				var dir := 1.0 if d.x >= 0.0 else -1.0
				a.position.x = clampf(a.position.x - dir * push, 90.0, SIZE.x - 90.0)
				b.position.x = clampf(b.position.x + dir * push, 90.0, SIZE.x - 90.0)
				if absf(b.position.x - a.position.x) < 8.0:  # pinned at an edge: separate vertically
					b.position.y = clampf(b.position.y + 8.0, 140.0, SIZE.y - 40.0)
		if not moved:
			break


func set_focus(i: int) -> void:
	if i < 0 or i >= hotspots.size() or i == focus_index:
		return
	focus_index = i
	for k in hotspots.size():
		(hotspots[k] as Hotspot).set_focused(k == i)
	var h: Hotspot = hotspots[i]
	focus_changed.emit(h.kind, h.target_id)


## Keyboard: step the focus left (-1) or right (+1); wraps around.
func cycle(step: int) -> void:
	if hotspots.is_empty():
		return
	set_focus(posmod(focus_index + step, hotspots.size()) if focus_index >= 0 else 0)


func focused() -> Hotspot:
	return hotspots[focus_index] if focus_index >= 0 and focus_index < hotspots.size() else null


## One clickable thing on the painted scene. Draws itself (no extra assets needed beyond portraits).
class Hotspot extends Button:
	var kind: String
	var target_id: String
	var display_name: String
	var focused_on: bool = false
	var tex: Texture2D
	var tag: Label
	var _t: float = 0.0

	func _init(k: String, id: String, nm: String) -> void:
		kind = k
		target_id = id
		display_name = nm
		flat = true
		focus_mode = Control.FOCUS_NONE
		var w := 64.0 if k == "npc" else (44.0 if k == "object" else 56.0)
		var h := 80.0 if k == "npc" else w
		custom_minimum_size = Vector2(w, h)
		size = Vector2(w, h)
		pivot_offset = Vector2(w / 2.0, h)
		if k == "npc":
			tex = PortraitArt.texture_for(id, "calm")
		tag = Label.new()
		tag.text = nm if k != "npc" else "%s\n%s" % [nm, PortraitArt.role_title(id)]
		tag.add_theme_font_size_override("font_size", 11)
		tag.add_theme_color_override("font_color", Color("fff2c9"))
		tag.add_theme_color_override("font_outline_color", Color("1a1208"))
		tag.add_theme_constant_override("outline_size", 4)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.text_direction = Control.TEXT_DIRECTION_RTL
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.z_index = 5   # names always read: draw above any portrait in front
		tag.custom_minimum_size = Vector2(120, 0)
		tag.position = Vector2(w / 2.0 - 60.0, h + 1.0)
		tag.visible = k == "npc"
		add_child(tag)

	# the node's position is the figure's FEET (npc) or centre (object/exit)
	func _ready() -> void:
		position -= Vector2(size.x / 2.0, size.y if kind == "npc" else size.y / 2.0)

	func set_focused(on: bool) -> void:
		focused_on = on
		tag.visible = on or kind == "npc"
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if kind != "npc":
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		match kind:
			"npc":
				_draw_figure()
			"object":
				var pulse := 0.5 + 0.5 * sin(_t * 3.0)
				var r := 10.0 + 4.0 * pulse + (4.0 if focused_on else 0.0)
				draw_circle(c, r + 8.0, Color(1.0, 0.85, 0.35, 0.10 + 0.10 * pulse))
				draw_circle(c, r, Color(1.0, 0.85, 0.35, 0.35 + 0.2 * pulse))
				draw_arc(c, r, 0, TAU, 24, Color("fff2c9"), 1.5)
			"exit":
				var col := Color("fff2c9") if focused_on else Color(1, 0.95, 0.75, 0.65)
				var pts := PackedVector2Array([Vector2(8, 6), Vector2(size.x - 8, c.y), Vector2(8, size.y - 6)])
				if position.x < 280.0:  # exits on the left side point left
					pts = PackedVector2Array([Vector2(size.x - 8, 6), Vector2(8, c.y), Vector2(size.x - 8, size.y - 6)])
				draw_colored_polygon(pts, col)

	func _draw_figure() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		if focused_on:
			draw_circle(Vector2(size.x / 2.0, size.y - 6.0), 26.0, Color(1.0, 0.85, 0.35, 0.35))
		if tex:
			draw_texture_rect(tex, rect, false)
		else:
			# costume-distinct stand-in: colour from the id, head + body
			var hue := float(target_id.hash() % 1000) / 1000.0
			var body := Color.from_hsv(hue, 0.45, 0.75)
			draw_rect(Rect2(14, 30, size.x - 28, size.y - 32), body)
			draw_circle(Vector2(size.x / 2.0, 22.0), 14.0, body.lightened(0.35))
		draw_rect(rect, Color(1, 0.95, 0.75, 0.9 if focused_on else 0.0), false, 2.0)
