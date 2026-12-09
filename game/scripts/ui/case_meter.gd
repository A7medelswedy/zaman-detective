class_name CaseMeter
extends PanelContainer
## Mission structure made visible: the active case's stage and live counts.
## Stages (levels): بداية -> أدلة -> مواجهة -> جاهز للمحاكمة -> محسومة.
## "Ready for trial" is computed from data: the player holds (or already used) evidence
## that breaks every lie of the case. Pure reader of CaseEngine state; never changes it.

const STAGES := ["بداية", "أدلة", "مواجهة", "جاهز للمحاكمة", "محسومة ✓"]

var _label: Label  # full plain text (kept for tests and logs, not shown)
var _keys: HBoxContainer
var _step: Label
var _case: Label
var _clue_n: Label
var _clue_bar: ProgressBar
var _lie_n: Label
var _lie_bar: ProgressBar
var _title: Label

const GOLD := Color("d9b45a")
const MUTED := Color("c9b99a")
const INK := Color("f3e7c9")
const KEY_RE := "\\s*\\(([A-Z])\\)"


func _init() -> void:
	visible = false  # empty until the first refresh
	position = Vector2(6, 50)   # top-left, just under the HUD bar (V23 HUD is two lines tall)
	custom_minimum_size = Vector2(168, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# V23 (owner: the old card was ugly): RTL card with a clear hierarchy:
	# "الهدف الحالي" title + key chips, the step (1-2 lines), the case as a muted subtitle, two small meters.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("17120d", 0.92)
	sb.border_color = Color("8a6a2c")
	sb.set_border_width_all(1)
	sb.border_width_right = 3
	sb.border_color = Color("c8a85a")
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 9
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.layout_direction = Control.LAYOUT_DIRECTION_RTL  # the root stays LTR so its position is not mirrored
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	_label = Label.new()
	_label.visible = false
	col.add_child(_label)
	var head := HBoxContainer.new()
	head.layout_direction = Control.LAYOUT_DIRECTION_RTL
	head.add_theme_constant_override("separation", 4)
	_title = _text(9, GOLD, "الهدف الحالي")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	col.add_child(head)
	var step_row := HBoxContainer.new()
	step_row.add_theme_constant_override("separation", 4)
	_step = _text(10, INK)
	_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step.add_theme_constant_override("line_spacing", -3)
	_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step.custom_minimum_size.x = 132.0
	step_row.add_child(_step)
	_keys = HBoxContainer.new()  # the key as a keycap at the end of the step, never inside the sentence
	_keys.add_theme_constant_override("separation", 2)
	_keys.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	step_row.add_child(_keys)
	col.add_child(step_row)
	_case = _text(9, MUTED)
	col.add_child(_case)
	var meters := HBoxContainer.new()
	meters.layout_direction = Control.LAYOUT_DIRECTION_RTL
	meters.add_theme_constant_override("separation", 10)
	col.add_child(meters)
	var m1 := _meter(meters, "الأدلة", Color("c8a85a"))
	_clue_n = m1[0]
	_clue_bar = m1[1]
	var m2 := _meter(meters, "الكذبات", Color("d27a5a"))
	_lie_n = m2[0]
	_lie_bar = m2[1]


func _text(px: int, col: Color, s: String = "") -> Label:
	var l := Label.new()
	l.text = s
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.language = "ar"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT  # RTL layout: LEFT is the start (right) edge
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


## "الأدلة 0/15" over a thin bar; the count is its own LTR label so the order never flips.
func _meter(row: Control, name_ar: String, col: Color) -> Array:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.layout_direction = Control.LAYOUT_DIRECTION_RTL
	top.add_theme_constant_override("separation", 4)
	var name_l := _text(9, MUTED, name_ar)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	var n := Label.new()
	n.text_direction = Control.TEXT_DIRECTION_LTR
	n.add_theme_font_size_override("font_size", 9)
	n.add_theme_color_override("font_color", INK)
	top.add_child(n)
	v.add_child(top)
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(60, 3)
	b.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("4a3b24")
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	v.add_child(b)
	row.add_child(v)
	return [n, b]


## A key as a small keycap chip ("E"), shown next to the title instead of inside the sentence.
static func keycap(k: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2e2418")
	sb.border_color = Color("d9b45a")
	sb.set_border_width_all(1)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = k
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color("f3e7c9"))
	p.add_child(l)
	return p


## Splits "كلّمه (E) وافحص" into the sentence without the key markers and the list of keys.
static func split_keys(text: String) -> Array:
	var re := RegEx.new()
	re.compile(KEY_RE)
	var keys: Array[String] = []
	for m in re.search_all(text):
		if not keys.has(m.get_string(1)):
			keys.append(m.get_string(1))
	return [re.sub(text, "", true).strip_edges(), keys]


static func stage_of(engine: CaseEngine) -> int:
	if engine == null or engine.case_data.is_empty():
		return -1
	if engine.solved:
		return 4
	var lies: Array = engine.case_data.get("lies", [])
	var clues: Array = engine.case_data.get("clues", [])
	var broken := 0
	var got := 0
	for c: Dictionary in clues:
		if str(c.get("id", "")) in engine.owned_clues:
			got += 1
	var ready := not lies.is_empty()
	for l: Dictionary in lies:
		var lid := str(l.get("id", ""))
		if lid in engine.broken_lies:
			broken += 1
			continue
		var can := false
		for c: Dictionary in clues:
			if str(c.get("id", "")) in engine.owned_clues and lid in (c.get("contradicts", []) as Array):
				can = true
				break
		if not can:
			ready = false
	if ready:
		return 3
	if broken > 0:
		return 2
	if got > 0:
		return 1
	return 0


func refresh(engine: CaseEngine) -> void:
	var stage := stage_of(engine)
	if stage < 0:
		visible = false
		return
	visible = true
	var clues: Array = engine.case_data.get("clues", [])
	var lies: Array = engine.case_data.get("lies", [])
	var got := 0
	for c: Dictionary in clues:
		if str(c.get("id", "")) in engine.owned_clues:
			got += 1
	var broken := 0
	for l: Dictionary in lies:
		if str(l.get("id", "")) in engine.broken_lies:
			broken += 1
	var col := "ffd98a"
	if stage == 3:
		col = "9ae6a0"
	elif stage == 4:
		col = "7ad0ff"
	# V13.3: "story" difficulty shows the full next step (who / where) for free
	var story := GameState.prefs.difficulty == "story"
	var next := Hints.next_hint(engine) if story else Hints.objective(engine)
	var title := str(engine.case_data.get("title", ""))
	_label.text = "الخطوة: %s
%s — %s
أدلة %d/%d · كذبات %d/%d" % [
		next, title, STAGES[stage], got, clues.size(), broken, lies.size(),
	]
	var parts := split_keys(next)
	_step.text = str(parts[0])
	for k in _keys.get_children():
		k.queue_free()
	if (parts[1] as Array).size() == 1:  # one key = one clear action; several keys stay in the sentence's meaning only
		_keys.add_child(keycap(str(parts[1][0])))
	_case.text = "%s · %s" % [title, STAGES[stage]]
	_case.add_theme_color_override("font_color", Color(col) if stage >= 3 else MUTED)
	_clue_n.text = "%d/%d" % [got, clues.size()]
	_clue_bar.max_value = maxi(1, clues.size())
	_clue_bar.value = got
	_lie_n.text = "%d/%d" % [broken, lies.size()]
	_lie_bar.max_value = maxi(1, lies.size())
	_lie_bar.value = broken
	reset_size()


## V23: a long inner-voice line uses a wide card that reaches over this corner; step aside while it shows
## (the thought is a short story beat, the objective comes back right after).
func _process(delta: float) -> void:
	var covered := false
	for n in get_tree().get_nodes_in_group(InnerVoice.GROUP):
		var iv := n as InnerVoice
		if iv != null and iv.visible and iv._bg != null and iv._bg.visible and iv._bg.offset_left < position.x + size.x:
			covered = true
			break
	if covered:
		modulate.a = 0.0  # at once: two texts must never mix
	elif modulate.a < 1.0:
		modulate.a = move_toward(modulate.a, 1.0, delta * 6.0)
