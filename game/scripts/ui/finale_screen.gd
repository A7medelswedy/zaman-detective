class_name FinaleScreen
extends CanvasLayer
## Finale in the Clock Room, in steps so text never sits behind the buttons (V19):
##   1. the scene (Archivist + Forger lines) in a scrolling panel, then "كمّل"
##   2. confront the Archivist: which detail links the three traces (code checks the answer)
##   3. the Forger's mirror line (built from the player's flags) and the choices, each with
##      its consequence; a locked choice says why
##   4. the ending card + closing line
## Code computes the ending (MetaPlot.ending_for, gated by mercy).

signal finished(ending_id: String)

var _root: VBoxContainer
var _text: RichTextLabel
var _actions: VBoxContainer
var step := "scene"   # scene -> link -> choice -> ending


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0d0a1a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var chamber := PortalHub._HubBackdrop.new()  # the finale happens in the Clock Room
	chamber.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(chamber)
	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.offset_left = 48
	_root.offset_right = -48
	_root.offset_top = 16
	_root.offset_bottom = -12
	_root.add_theme_constant_override("separation", 8)
	add_child(_root)
	var card := PanelContainer.new()   # opaque reading panel: text never floats over the clock art
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("120e20", 0.92)
	sb.border_color = Color("c9a24a", 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(card)
	_text = RichTextLabel.new()
	_text.text_direction = Control.TEXT_DIRECTION_RTL
	_text.scroll_active = true
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("normal_font_size", 13)
	_text.add_theme_color_override("default_color", Color("e8dfc8"))
	card.add_child(_text)
	_actions = VBoxContainer.new()   # the buttons get their own row under the panel
	_actions.add_theme_constant_override("separation", 4)
	_root.add_child(_actions)
	show_scene()


func _style_choice(b: Button) -> void:
	var mk := func(bg: Color, edge: Color, edge_w: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = edge
		s.set_border_width_all(1)
		s.border_width_right = edge_w
		s.set_corner_radius_all(2)
		s.set_content_margin_all(6)
		return s
	b.add_theme_stylebox_override("normal", mk.call(Color("1c1630", 0.96), Color("c9a24a"), 3))
	b.add_theme_stylebox_override("hover", mk.call(Color("2a2244", 0.98), Color("f2c660"), 4))
	b.add_theme_stylebox_override("pressed", mk.call(Color("141024", 0.98), Color("c9a24a"), 3))
	b.add_theme_stylebox_override("disabled", mk.call(Color("100d18", 0.92), Color("3a3448"), 2))
	b.add_theme_color_override("font_color", Color("f0e6cf"))
	b.add_theme_color_override("font_hover_color", Color("fff6dd"))
	b.add_theme_color_override("font_disabled_color", Color("8a8296"))
	b.add_theme_font_size_override("font_size", 12)
	b.text_direction = Control.TEXT_DIRECTION_RTL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 26)


func _button(label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	_style_choice(b)
	if cb.is_valid():
		b.pressed.connect(cb)
	_actions.add_child(b)
	return b


func _clear_actions() -> void:
	for c in _actions.get_children():
		_actions.remove_child(c)
		c.queue_free()


## Text of the finale scene (Archivist + Forger lines), testable without UI.
static func scene_text() -> String:
	var parts: PackedStringArray = []
	for l: Dictionary in GameState.meta.hub_lines(GameState.fragments.size()):
		var who := "أمين الأرشيف" if l.get("speaker", "") == "archivist" else "المزوّر"
		parts.append("%s: %s" % [who, l.get("text_ar", "")])
	return "\n\n".join(parts)


## The same scene for the screen: a heading, then each speaker's name in its own colour (V20: not a wall of text).
static func scene_bbcode() -> String:
	var parts: PackedStringArray = ["[center][font_size=17][color=#e0b85a]غرفة الساعة: المواجهة الأخيرة[/color][/font_size][/center]"]
	for l: Dictionary in GameState.meta.hub_lines(GameState.fragments.size()):
		var arch: bool = l.get("speaker", "") == "archivist"
		var who := "أمين الأرشيف" if arch else "المزوّر"
		var col := "#8fc6e8" if arch else "#e57a6a"
		parts.append("[b][color=%s]%s:[/color][/b] %s" % [col, who, str(l.get("text_ar", "")).replace("[", "(")])
	return "

".join(parts)


## V23: the scene plays one line at a time (a dialogue beat, not a wall of text): earlier lines dim,
## the newest is bright, and "كمّل" reveals the next one; after the last line it moves to the confrontation.
var _shown := 0


func show_scene() -> void:
	step = "scene"
	_text.bbcode_enabled = true
	_shown = 1
	_render_scene()
	_clear_actions()
	_button("كمّل", _next_line)
	_focus_first()


func _next_line() -> void:
	if _shown >= GameState.meta.hub_lines(GameState.fragments.size()).size():
		show_link()
		return
	_shown += 1
	_render_scene()


func _render_scene() -> void:
	var lines: Array = GameState.meta.hub_lines(GameState.fragments.size())
	var parts: PackedStringArray = ["[center][font_size=17][color=#e0b85a]غرفة الساعة: المواجهة الأخيرة[/color][/font_size][/center]"]
	for i in mini(_shown, lines.size()):
		var l: Dictionary = lines[i]
		var arch: bool = l.get("speaker", "") == "archivist"
		var who := "أمين الأرشيف" if arch else "المزوّر"
		var newest := i == _shown - 1
		var col := ("#8fc6e8" if arch else "#e57a6a") if newest else "#6f6a80"
		var body_col := "#f0e6cf" if newest else "#8f889c"
		parts.append("[b][color=%s]%s:[/color][/b] [color=%s]%s[/color]" % [col, who, body_col, str(l.get("text_ar", "")).replace("[", "(")])
	_text.text = "

".join(parts)
	_text.scroll_to_line(maxi(0, _text.get_line_count() - 1))


## Step 2: confront the Archivist with the three slips (light confront: pick the link).
func show_link() -> void:
	var q := GameState.meta.link_question()
	if q.is_empty():
		show_choices()
		return
	step = "link"
	_text.text = str(q.get("prompt_ar", ""))
	_clear_actions()
	for o: Dictionary in q.get("options", []):
		var oid := str(o.get("id", ""))
		var b := _button(str(o.get("text_ar", "")), Callable())
		b.pressed.connect(func() -> void: answer_link(oid, b))
	_focus_first()


## Returns true when the answer was right (then the confession and the choices follow).
func answer_link(option_id: String, b: Button = null) -> bool:
	var q := GameState.meta.link_question()
	if GameState.meta.link_correct(option_id):
		show_choices(str(q.get("confession_ar", "")))
		return true
	if b != null:
		b.disabled = true
	_text.text = "%s\n\n%s" % [str(q.get("prompt_ar", "")), str(q.get("wrong_ar", ""))]
	return false


## Step 3: the mirror line and the choices, each with its consequence.
func show_choices(lead: String = "") -> void:
	step = "choice"
	var parts: PackedStringArray = []
	if lead != "":
		parts.append(lead)
	var mirror := GameState.meta.mirror_line(GameState.timeline_manager.get_flags())
	if mirror != "":
		parts.append(mirror)
	parts.append("قرارك:")
	_text.text = "\n\n".join(parts)
	_clear_actions()
	for c: Dictionary in GameState.meta.finale_choices(GameState.mercy()):
		var open := bool(c.get("available", false))
		var label := str(c.get("text_ar", ""))
		label += "\n" + (str(c.get("preview_ar", "")) if open else str(c.get("locked_ar", "مقفولة: محتاج رحمة أكتر")))
		var b := _button(label, choose.bind(str(c.get("id", ""))))
		b.disabled = not open
	_focus_first()


## Apply a choice; returns the ending id ("" if locked/unknown).
func choose(choice_id: String) -> String:
	var ending_id := GameState.meta.ending_for(choice_id, GameState.mercy())
	if ending_id == "":
		return ""
	step = "ending"
	GameState.ending_id = ending_id
	GameState.save_game()
	_clear_actions()
	var e := GameState.meta.ending(ending_id)
	_text.text = ending_text(e)
	var closing := GameState.meta.closing_line()
	if closing != "":
		_text.text += "\n\n" + closing
	var end_b := _button("النهاية", Callable())
	end_b.pressed.connect(func() -> void:
		end_b.disabled = true  # one press: the hub is built once
		finished.emit(ending_id))
	_focus_first()
	return ending_id


static func ending_text(e: Dictionary) -> String:
	var lines: PackedStringArray = []
	lines.append(str(e.get("title_ar", "")))
	lines.append("\n" + str(e.get("text_ar", "")))
	lines.append("\n" + str(e.get("inner_voice", "")))
	lines.append("\nمن التاريخ:")
	for h in e.get("history_ar", []):
		lines.append("• " + str(h))
	return "\n".join(lines)


## Keyboard / gamepad: the first enabled button of each step takes focus (Enter plays the finale).
func _focus_first() -> void:
	for c in _actions.get_children():
		if c is Button and not (c as Button).disabled and c.is_inside_tree():
			(c as Button).call_deferred("grab_focus")
			return
