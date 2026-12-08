class_name EvidenceWeb
extends Control
## Outer Wilds ship-log style case web: recorded statements (right, RTL) linked to the clues
## that break them (left). Gold thick edge = lie already broken; faint edge = the player holds
## the breaking clue but has not confronted yet. Shows ONLY discovered state: recorded
## statements, owned clues, broken lies — the case's truth never leaks early.

const FONT := preload("res://assets/fonts/Cairo.ttf")

var _engine: CaseEngine


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var b := Button.new()
	b.text = "قفل"
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	b.offset_left = -40.0
	b.offset_right = 40.0
	b.offset_top = -40.0
	b.offset_bottom = -12.0
	b.pressed.connect(func() -> void: visible = false)
	add_child(b)


func open(engine: CaseEngine) -> void:
	_engine = engine
	visible = true
	queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		visible = false
		get_viewport().set_input_as_handled()


func _panel_rect(vs: Vector2) -> Rect2:
	var w := minf(vs.x * 0.86, 560.0)
	var h := minf(vs.y * 0.72, 260.0)
	return Rect2((vs - Vector2(w, h)) * 0.5 + Vector2(0, -4), Vector2(w, h))


func _fit(t: String, max_px: float, fsize: int) -> String:
	while t.length() > 4 and FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x > max_px:
		t = t.substr(0, t.length() - 4).strip_edges() + "…"
	return t


func _draw_right(t: String, right_x: float, y: float, fsize: int, col: Color) -> void:
	var tw := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize).x
	draw_string(FONT, Vector2(right_x - tw, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsize, col)


func _draw() -> void:
	if _engine == null:
		return
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.05, 0.04, 0.03, 0.88))
	var r := _panel_rect(vs)
	draw_rect(r, Color(0.10, 0.08, 0.05, 0.95))
	draw_rect(r, UIKit.GOLD, false, 2.0)
	draw_rect(r.grow(-3.0), Color(UIKit.GOLD, 0.3), false, 1.0)
	draw_string(FONT, Vector2(vs.x * 0.5, r.position.y - 10.0), "شبكة القضية: %s" % str(_engine.case_data.get("title", "")), HORIZONTAL_ALIGNMENT_CENTER, 0.0, 15, UIKit.GOLD)

	var recorded: Array = _engine.recorded_statements
	var owned: Array = _engine.owned_clues
	if recorded.is_empty() and owned.is_empty():
		draw_string(FONT, Vector2(vs.x * 0.5, vs.y * 0.5), "لسه مفيش أقوال أو أدلة — كلّم الناس وافحص الأماكن", HORIZONTAL_ALIGNMENT_CENTER, 0.0, 12, Color("c9bda8"))
		return

	var pad := 10.0
	var gap := 64.0  # the channel the edges are drawn in
	var col_w := (r.size.x - pad * 2.0 - gap) / 2.0
	var lie_x := r.end.x - pad - col_w   # right column (RTL): statements
	var clue_x := r.position.x + pad     # left column: clues
	var top := r.position.y + 26.0
	var col_h := r.size.y - 50.0  # room for the legend line at the bottom

	draw_string(FONT, Vector2(lie_x + col_w - 40.0, top - 8.0), "الأقوال", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("e8a0a0"))
	draw_string(FONT, Vector2(clue_x, top - 8.0), "الأدلة", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("7ad0ff"))

	# Relevant clues only: owned AND tied to a recorded lie. The rest live in the notebook list.
	var rel_clues: Array = []
	var recorded_lie_ids: Array = []
	for s: Dictionary in recorded:
		recorded_lie_ids.append(str(s["lie_id"]))
	for cid in owned:
		var c := _engine.get_clue(str(cid))
		if c.is_empty():
			continue
		for lid: String in (c.get("contradicts", []) as Array):
			if lid in recorded_lie_ids:
				rel_clues.append(str(cid))
				break

	var lie_rects := {}
	var n_l: int = recorded.size()
	var card_h_l := clampf((col_h - (n_l - 1) * 6.0) / maxf(1.0, float(n_l)), 22.0, 42.0)
	var y := top
	for s: Dictionary in recorded:
		var lid := str(s["lie_id"])
		var lie := _engine.get_lie(lid)
		var broken := lid in _engine.broken_lies
		var rc := Rect2(Vector2(lie_x, y), Vector2(col_w, card_h_l))
		lie_rects[lid] = rc
		var npc_name := str(_engine.get_npc(str(s["npc_id"])).get("name", ""))
		draw_rect(rc, Color(0.16, 0.07, 0.06, 0.9) if not broken else Color(0.10, 0.14, 0.08, 0.9))
		draw_rect(rc, Color("c05a4a") if not broken else Color("9ae6a0"), false, 1.0)
		_draw_right(_fit("%s%s" % [npc_name, " ✓ كذب مكشوف" if broken else ""], col_w - 8.0, 9), rc.end.x - 4.0, rc.position.y + 12.0, 9, Color("f2e9d4"))
		if card_h_l > 28.0:
			_draw_right(_fit("«%s»" % str(lie.get("false_statement", "")), col_w - 8.0, 8), rc.end.x - 4.0, rc.position.y + 24.0, 8, Color("c9b0a0"))
		y += card_h_l + 6.0

	var clue_rects := {}
	var n_c: int = rel_clues.size()
	var card_h_c := clampf((col_h - (n_c - 1) * 4.0) / maxf(1.0, float(n_c)), 14.0, 34.0)
	y = top
	for cid: String in rel_clues:
		var c := _engine.get_clue(cid)
		var rc2 := Rect2(Vector2(clue_x, y), Vector2(col_w, card_h_c))
		clue_rects[cid] = rc2
		draw_rect(rc2, Color(0.06, 0.10, 0.16, 0.9))
		draw_rect(rc2, Color("5a90c0"), false, 1.0)
		draw_string(FONT, rc2.position + Vector2(4.0, card_h_c * 0.5 + 2.0), _fit(str(c.get("text", "")), col_w - 8.0, 8), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Color("cfe4f4"))
		y += card_h_c + 4.0

	# Edges: clue -> each recorded lie it contradicts
	for cid: String in rel_clues:
		var c := _engine.get_clue(cid)
		for lid: String in (c.get("contradicts", []) as Array):
			if not lie_rects.has(lid):
				continue
			var a: Vector2 = (clue_rects[cid] as Rect2).get_center() + Vector2(col_w * 0.5, 0)
			var b: Vector2 = (lie_rects[lid] as Rect2).get_center() - Vector2(col_w * 0.5, 0)
			var broken2 := lid in _engine.broken_lies
			draw_line(a, b, Color(UIKit.GOLD, 0.95) if broken2 else Color("c9bda8", 0.30), 2.2 if broken2 else 1.0)

	# Legend, below the panel
	var ly := r.end.y + 14.0
	draw_line(Vector2(r.position.x + 14.0, ly - 4.0), Vector2(r.position.x + 30.0, ly - 4.0), Color(UIKit.GOLD, 0.95), 2.2)
	draw_string(FONT, Vector2(r.position.x + 34.0, ly), "كذبة اتكسرت", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Color("c9bda8"))
	draw_line(Vector2(r.position.x + 110.0, ly - 4.0), Vector2(r.position.x + 126.0, ly - 4.0), Color("c9bda8", 0.30), 1.0)
	draw_string(FONT, Vector2(r.position.x + 130.0, ly), "عندك الدليل — واجه صاحب القول", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Color("c9bda8"))
