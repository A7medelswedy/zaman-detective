class_name CaseMeter
extends PanelContainer
## Mission structure made visible: the active case's stage and live counts.
## Stages (levels): بداية -> أدلة -> مواجهة -> جاهز للمحاكمة -> محسومة.
## "Ready for trial" is computed from data: the player holds (or already used) evidence
## that breaks every lie of the case. Pure reader of CaseEngine state; never changes it.

const STAGES := ["بداية", "أدلة", "مواجهة", "جاهز للمحاكمة", "محسومة ✓"]

var _label: Label


func _init() -> void:
	visible = false  # empty until the first refresh
	position = Vector2(8, 30)   # top-left, just under the HUD bar
	custom_minimum_size = Vector2(128, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Ahmed's ruling (2 Dec): the ornate era panel here is too big, loud and naggy.
	# Compact flat card instead: one consistent warm dark, thin gold line, tight margins.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1d1712", 0.92)
	sb.border_color = Color("c8a85a")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.text_direction = Control.TEXT_DIRECTION_RTL
	_label.add_theme_font_size_override("font_size", 10)
	add_child(_label)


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
	_label.add_theme_color_override("font_color", Color(col))
	# V13.3: "story" difficulty shows the full next step (who / where) for free; the longer text wraps
	var story := GameState.prefs.difficulty == "story"
	# fixed width in every mode: the inner voice and toasts start at x=192
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 164.0
	var next := Hints.next_hint(engine) if story else Hints.objective(engine)
	_label.text = "الخطوة: %s\n%s — %s\nأدلة %d/%d · كذبات %d/%d" % [
		next, str(engine.case_data.get("title", "")), STAGES[stage], got, clues.size(), broken, lies.size(),
	]
	reset_size()
