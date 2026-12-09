class_name DialoguePanel
extends PanelContainer
## RTL chat box (V19 redesign), three rows inside a thin era-accent frame:
##   1. header: name + role, and a small icon row (confront / phone / close)
##   2. scrolling transcript: earlier lines dim, the current NPC reply bright (typewriter),
##      suggested questions as plain dim text under it
##   3. input row with ONE accent button
## It only shows text; the reply source is decided by whoever listens to `player_said`.
## Everything scrolls or wraps, so nothing is clipped at 640x360 or at 150% text size.

signal player_said(npc_id: String, text: String)
signal confront_requested(npc_id: String)
signal phone_used(npc_id: String)
signal court_requested(npc_id: String)  # V24: this NPC is the case's judge
signal closed

## V20: was the last sentence typed by the player (true) or sent by a suggestion chip (false)?
var last_typed := true
var _chip_send := false

const CHARS_PER_SEC := 45.0
const BLIP_EVERY := 4
const VIEW := Vector2(640, 360)
const MARGIN := 8.0
const PANEL_W := 624.0
const PORTRAIT := 72.0
const HISTORY_MAX := 6   # earlier lines kept in the transcript (player + NPC)
## One accent per era; gold only on the pharaonic screen (used once: the send button + frame line).
const ACCENT := {"prehistoric": Color("c2703a"), "pharaonic": Color("c8a24a"), "fatimid": Color("3f7d8c"), "": Color("c8a24a")}
const BG := Color("14110e")
const INK := Color("efe6d2")
const DIM := Color("9c927e")

var npc_id: String = ""
var name_label: Label
var role_label: Label
var body: RichTextLabel      # the current NPC reply (typewriter)
var history: RichTextLabel   # earlier exchanges, dim
var scroll: ScrollContainer
var input: LineEdit
var send_btn: Button
var confront_btn: Button
var phone_btn: Button
var court_btn: Button
var close_btn: Button
var portrait: Portrait
var bust: Bust3D  # live 3D portrait, used when the 3D world is on
var art: TextureRect  # AI-generated portrait; hidden when no image exists
var thinking: bool = false
var chips: HFlowContainer
var _dots_t: float = 0.0
var _tween: Tween
var _blip_last: int = 0
var _lines: PackedStringArray = []
var _box: StyleBoxFlat


func _init() -> void:
	visible = false
	theme = UIKit.compact_theme()
	_box = StyleBoxFlat.new()
	_box.bg_color = BG
	_box.set_border_width_all(1)
	_box.set_corner_radius_all(2)
	_box.shadow_size = 0
	_box.set_content_margin_all(6)
	add_theme_stylebox_override("panel", _box)
	custom_minimum_size = Vector2(PANEL_W, 0)
	size = Vector2(PANEL_W, 124)
	var outer := HBoxContainer.new()
	outer.layout_direction = Control.LAYOUT_DIRECTION_RTL
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	# portrait column (~72 px): 3D bust, generated art, or the code-drawn fallback
	var pcol := VBoxContainer.new()
	pcol.alignment = BoxContainer.ALIGNMENT_BEGIN
	outer.add_child(pcol)
	portrait = Portrait.new()
	portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	pcol.add_child(portrait)
	bust = Bust3D.new()
	bust.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	bust.visible = false
	pcol.add_child(bust)
	art = TextureRect.new()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.visible = false
	pcol.add_child(art)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	outer.add_child(v)
	# row 1: header
	var head := HBoxContainer.new()
	head.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(head)
	name_label = Label.new()
	name_label.text_direction = Control.TEXT_DIRECTION_RTL
	name_label.add_theme_color_override("font_color", INK)
	head.add_child(name_label)
	role_label = Label.new()
	role_label.text_direction = Control.TEXT_DIRECTION_RTL
	role_label.add_theme_color_override("font_color", DIM)
	role_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_label.clip_text = true
	role_label.visible = false
	head.add_child(role_label)
	confront_btn = _icon_btn(head, "واجهه", "واجهه بدليل عنده تناقض", func() -> void: confront_requested.emit(npc_id))
	confront_btn.add_theme_color_override("font_color", INK)  # the core mechanic: framed in the era accent (apply_accent)
	phone_btn = _icon_btn(head, "موبايل", "ورّيه الموبايل (اختبار المفارقة الزمنية)", func() -> void: phone_used.emit(npc_id))
	court_btn = _icon_btn(head, "المحكمة", "اعرض قضيتك عليه: هو اللي بيحكم في القضية دي (C)", func() -> void: court_requested.emit(npc_id))
	court_btn.add_theme_color_override("font_color", Color("e8c766"))
	court_btn.visible = false
	close_btn = _icon_btn(head, "قفل", "قفل المحادثة (Esc)", close)
	# row 2: transcript
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 52)
	v.add_child(scroll)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	scroll.add_child(tv)
	history = _rich(DIM)
	history.visible = false
	tv.add_child(history)
	body = _rich(INK)
	tv.add_child(body)
	# V19 review P0: suggestions sit in a fixed wrapping row above the input, never cut inside the transcript
	chips = HFlowContainer.new()
	chips.layout_direction = Control.LAYOUT_DIRECTION_RTL
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 2)
	v.add_child(chips)
	# row 3: input + one accent button
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(row)
	input = LineEdit.new()
	input.placeholder_text = "اكتب سؤالك..."
	input.text_direction = Control.TEXT_DIRECTION_RTL
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.text_submitted.connect(func(_t: String) -> void: _send())
	row.add_child(input)
	send_btn = Button.new()
	send_btn.text = "اسأل"
	send_btn.focus_mode = Control.FOCUS_NONE
	send_btn.pressed.connect(_send)
	row.add_child(send_btn)
	resized.connect(_dock)
	apply_accent("")


func _rich(col: Color) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.text_direction = Control.TEXT_DIRECTION_RTL
	r.bbcode_enabled = false
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_color_override("default_color", col)
	return r


## Small, flat, dim header button (the "icon row"): text only, no frame until hovered.
func _icon_btn(parent: Node, label: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.tooltip_text = tip
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", INK)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## Era accent: the 1 px frame and the single filled button. Called on open (era from Icons.era_flavor).
func apply_accent(era_id: String) -> void:
	var col: Color = ACCENT.get(era_id, ACCENT[""])
	_box.border_color = col.darkened(0.15)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": col, "hover": col.lightened(0.15), "pressed": col.darkened(0.2), "disabled": col.darkened(0.5)}[st]
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		send_btn.add_theme_stylebox_override(st, sb)
	send_btn.add_theme_color_override("font_color", Color("101010") if col.get_luminance() > 0.45 else Color("ffffff"))
	send_btn.add_theme_color_override("font_hover_color", send_btn.get_theme_color("font_color"))
	# confront = the core mechanic: an outline in the era accent (not filled, so send stays the one filled button)
	confront_btn.flat = false
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var ob := StyleBoxFlat.new()
		ob.bg_color = Color(col, 0.18 if st == "hover" else 0.0)
		ob.border_color = col
		ob.set_border_width_all(1)
		ob.set_corner_radius_all(2)
		ob.content_margin_left = 6
		ob.content_margin_right = 6
		confront_btn.add_theme_stylebox_override(st, ob)


## Keep the box docked to the bottom of the 640x360 view whatever its height (text size grows it).
func _dock() -> void:
	var h := maxf(size.y, get_combined_minimum_size().y)
	position = Vector2((VIEW.x - PANEL_W) * 0.5, VIEW.y - h - MARGIN)


## Suggested questions as plain dim text lines under the reply; clicking one asks it.
func set_suggestions(questions: Array) -> void:
	for c in chips.get_children():
		chips.remove_child(c)
		c.queue_free()
	for q in questions:
		var text := str(q)
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.text_direction = Control.TEXT_DIRECTION_RTL
		b.add_theme_color_override("font_color", DIM)
		b.add_theme_color_override("font_hover_color", INK)
		for st in ["normal", "hover", "pressed", "focus"]:  # a quiet 1 px pill: clearly clickable, still dim
			var e := StyleBoxFlat.new()
			e.bg_color = Color(1, 1, 1, 0.04 if st == "normal" else 0.10)
			e.border_color = Color(DIM, 0.45)
			e.set_border_width_all(1)
			e.set_corner_radius_all(2)
			e.content_margin_left = 6
			e.content_margin_right = 6
			e.content_margin_top = 0
			e.content_margin_bottom = 0
			b.add_theme_stylebox_override(st, e)
		b.pressed.connect(func() -> void: ask(text))
		chips.add_child(b)


func ask(text: String) -> void:
	if thinking:
		return
	input.text = text
	_chip_send = true
	_send()
	_chip_send = false


## Swap to the generated image for this mood; fall back to the code-drawn portrait.
func _refresh_art(mood: String) -> void:
	if Realm3D.enabled():
		# V24 (owner): no painted portraits in the 3D game: the live 3D bust of the same model, or name only.
		var ok := bust.show_npc(npc_id)
		bust.visible = ok
		bust.get_parent().visible = ok
		if ok:
			bust.set_talking(mood != "calm" or thinking)
		art.visible = false
		portrait.visible = false
		return
	bust.visible = false
	var tex := PortraitArt.texture_for(npc_id, mood)
	art.texture = tex
	art.visible = tex != null
	portrait.visible = tex == null


func open_for(id: String, display_name: String) -> void:
	npc_id = id
	name_label.text = display_name
	var title := PortraitArt.role_title(id)
	role_label.text = "· " + title if title != "" else ""
	role_label.visible = title != ""
	_lines.clear()
	history.text = ""
	history.visible = false
	body.text = ""
	portrait.mood = "calm"
	_refresh_art("calm")
	apply_accent(Icons.era_flavor)
	court_btn.visible = GameState.engine != null and CourtEngine.is_judge(GameState.engine.case_data, id)
	visible = true
	_dock()
	input.editable = true
	input.grab_focus()
	Juice.pop_in(self)
	NpcVoice.play(self, id, "g1")


func close() -> void:
	if _tween:
		_tween.kill()
	thinking = false
	visible = false
	closed.emit()


## "Thinking" state; call right after the player sends (must appear within 100 ms).
func show_thinking() -> void:
	thinking = true
	portrait.mood = "thinking"
	_refresh_art("calm")
	_dots_t = 0.0
	body.text = "..."
	input.editable = false
	_scroll_end()


func _process(delta: float) -> void:
	if thinking:
		_dots_t += delta
		body.text = ".".repeat(1 + int(_dots_t * 3.0) % 3)


## Typewriter reveal of an NPC line. Returns immediately; text appears over time.
func show_reply(text: String, mood: String = "calm") -> void:
	thinking = false
	portrait.mood = mood
	_refresh_art(mood)
	input.editable = true
	body.text = text
	body.visible_characters = 0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var n := text.length()
	_tween.tween_property(body, "visible_characters", n, maxf(0.05, n / CHARS_PER_SEC))
	# Typewriter blips: one soft tick every few characters.
	_blip_last = 0
	_tween.parallel().tween_method(_blip_tick, 0, n, maxf(0.05, n / CHARS_PER_SEC))
	_tween.finished.connect(_scroll_end)
	_scroll_end()
	if visible:
		input.grab_focus()


func _blip_tick(i: int) -> void:
	if i - _blip_last >= BLIP_EVERY:
		_blip_last = i
		Sound.play_sfx("blip")


## Skip the typewriter (used by tests and when the player presses a key).
func finish_typing() -> void:
	if _tween:
		_tween.kill()
	body.visible_characters = -1
	_scroll_end()


## Scroll so the current reply starts at the top of the transcript (history above, questions below).
func _scroll_end() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(scroll) and is_instance_valid(body):
		scroll.scroll_vertical = int(maxf(0.0, body.position.y - 2.0))


## Move the last reply and the new question into the dim history (a short running transcript).
func _push_history(question: String) -> void:
	var prev := body.text.strip_edges()
	if prev != "" and prev.trim_prefix(".") != "":
		_lines.append(prev)
	_lines.append("إنت: " + question)
	while _lines.size() > HISTORY_MAX:
		_lines.remove_at(0)
	history.text = "\n".join(_lines)
	history.visible = true


func _send() -> void:
	var t := input.text.strip_edges()
	if t == "" and _tween != null and _tween.is_running():
		finish_typing()  # Enter on an empty line skips the typewriter
	if t == "" or thinking:
		return
	input.text = ""
	last_typed = not _chip_send  # V20: only a sentence the player typed can unlock a «سؤال ذكي»
	_push_history(t)
	show_thinking()
	player_said.emit(npc_id, t)


## The character's first offline greeting: the same words its greeting clip (<npc>_g1) says. "" when none.
static func greeting_line(bank: Dictionary, npc_id: String) -> String:
	var greets: Variant = ((bank.get("npcs", {}) as Dictionary).get(npc_id, {}) as Dictionary).get("greet", [])
	if greets is Array and not (greets as Array).is_empty():
		return str((greets as Array)[0])
	return ""
