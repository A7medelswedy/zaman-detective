class_name EndCard
extends PanelContainer
## Shown after a correct accusation: verdict, the era's verified history note, fragment.
## V22 design (owner: "the case scenes have no design"): an era-coloured header with the fragment, a culprit
## card with portrait, motive and drawn stars, score pills, the history note in a scrolling body, sentence
## choices as two cards, and a footer. Public API unchanged: `label` is the body that callers append to.

signal continue_pressed

const W := 520.0
const H := 336.0

var label: RichTextLabel
var _report_btn: Button
var _continue_btn: Button
var _report_path := ""
var _sentence_row: HBoxContainer
var _title: Label
var _case_title: Label
var _fragment: HBoxContainer
var _portrait: TextureRect
var _culprit: Label
var _motive: Label
var _skills: Label
var _stars: StarRow
var _pills: HBoxContainer
var _header: PanelContainer
var _footer: HBoxContainer


## Three drawn stars (Cairo has no star glyph): filled gold for earned, outlined for not yet.
class StarRow:
	extends Control
	var earned := 0

	func _init() -> void:
		custom_minimum_size = Vector2(54, 16)

	func _draw() -> void:
		for i in 3:
			var c := Vector2(size.x - 9.0 - i * 18.0, size.y * 0.5)  # RTL: the first star sits on the right
			var pts := PackedVector2Array()
			for k in 10:
				var r := 7.5 if k % 2 == 0 else 3.2
				var a := -PI / 2.0 + k * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			if i < earned:
				draw_colored_polygon(pts, UIKit.GOLD)
			pts.append(pts[0])
			draw_polyline(pts, UIKit.GOLD if i < earned else Color(UIKit.GOLD, 0.45), 1.0, true)


func _init() -> void:
	visible = false
	position = Vector2((640.0 - W) * 0.5, 12)
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("17120d")
	sb.border_color = UIKit.GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(0)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	v.add_child(_build_header())
	var inner := MarginContainer.new()
	for side in ["left", "right"]:
		inner.add_theme_constant_override("margin_" + side, 12)
	inner.add_theme_constant_override("margin_bottom", 10)
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(inner)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	inner.add_child(body)
	body.add_child(_build_hero())
	label = RichTextLabel.new()
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.bbcode_enabled = false  # callers append plain text
	label.scroll_following = false
	label.custom_minimum_size = Vector2(0, 96)
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", 10)
	label.add_theme_color_override("default_color", Color("e9dfc6"))
	label.add_theme_constant_override("line_separation", 2)
	var well := PanelContainer.new()
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color("0f0c09")
	ws.border_color = Color(UIKit.GOLD, 0.25)
	ws.set_border_width_all(1)
	ws.set_corner_radius_all(6)
	ws.set_content_margin_all(8)
	well.add_theme_stylebox_override("panel", ws)
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	well.add_child(label)
	body.add_child(well)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 8)
	body.add_child(_footer)
	_continue_btn = Button.new()
	_continue_btn.text = "كمّل ←"
	_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_btn.custom_minimum_size = Vector2(0, 28)
	_continue_btn.add_theme_font_size_override("font_size", 12)
	_continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	_footer.add_child(_continue_btn)


func _build_header() -> Control:
	_header = PanelContainer.new()
	_header.custom_minimum_size = Vector2(0, 46)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_header.add_child(row)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	_title = UIKit.title_label("القضية اتحلّت")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_color", Color("fff3d6"))
	titles.add_child(_title)
	_case_title = Label.new()
	_case_title.text_direction = Control.TEXT_DIRECTION_RTL
	_case_title.add_theme_font_size_override("font_size", 10)
	_case_title.add_theme_color_override("font_color", Color("f3e7c9", 0.85))
	titles.add_child(_case_title)
	_fragment = HBoxContainer.new()
	_fragment.add_theme_constant_override("separation", 4)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.name = "FragIcon"
	_fragment.add_child(icon)
	var fl := Label.new()
	fl.text = "جزء البوابة\nرجع!"
	fl.text_direction = Control.TEXT_DIRECTION_RTL
	fl.add_theme_font_size_override("font_size", 9)
	fl.add_theme_color_override("font_color", Color("fff3d6"))
	fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fragment.add_child(fl)
	row.add_child(_fragment)
	return _header


func _build_hero() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var frame := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("0f0c09")
	fs.border_color = UIKit.GOLD
	fs.set_border_width_all(2)
	fs.set_corner_radius_all(6)
	fs.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", fs)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(58, 58)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(_portrait)
	row.add_child(frame)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 1)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(who)
	var tag := Label.new()
	tag.text = "الجاني"
	tag.text_direction = Control.TEXT_DIRECTION_RTL
	tag.add_theme_font_size_override("font_size", 9)
	tag.add_theme_color_override("font_color", Color(UIKit.GOLD, 0.9))
	who.add_child(tag)
	_culprit = Label.new()
	_culprit.text_direction = Control.TEXT_DIRECTION_RTL
	_culprit.add_theme_font_size_override("font_size", 14)
	_culprit.add_theme_color_override("font_color", Color("fff3d6"))
	who.add_child(_culprit)
	_motive = Label.new()
	_motive.text_direction = Control.TEXT_DIRECTION_RTL
	_motive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_motive.add_theme_font_size_override("font_size", 10)
	_motive.add_theme_color_override("font_color", Color("e9dfc6"))
	who.add_child(_motive)
	_skills = Label.new()
	_skills.text_direction = Control.TEXT_DIRECTION_RTL
	_skills.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skills.add_theme_font_size_override("font_size", 9)
	_skills.add_theme_color_override("font_color", Color("a8d08d"))
	who.add_child(_skills)
	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation", 4)
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(score)
	_stars = StarRow.new()
	_stars.size_flags_horizontal = Control.SIZE_SHRINK_END
	score.add_child(_stars)
	_pills = HBoxContainer.new()
	_pills.add_theme_constant_override("separation", 4)
	score.add_child(_pills)
	return row


func _pill(text: String, good: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.add_theme_font_size_override("font_size", 9)
	l.add_theme_color_override("font_color", Color("fff3d6") if good else Color("e9dfc6"))
	var s := StyleBoxFlat.new()
	s.bg_color = Color("3b5a2a") if good else Color("2c241b")
	s.border_color = Color(UIKit.GOLD, 0.5)
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	l.add_theme_stylebox_override("normal", s)
	return l


func _apply_era_look() -> void:
	var era := Icons.era_flavor
	var sk: Dictionary = UIKit.skin(era)
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(sk["accent"])
	hs.border_color = Color(sk["edge"])
	hs.border_width_bottom = 2
	hs.corner_radius_top_left = 9
	hs.corner_radius_top_right = 9
	hs.content_margin_left = 12
	hs.content_margin_right = 12
	hs.content_margin_top = 6
	hs.content_margin_bottom = 6
	_header.add_theme_stylebox_override("panel", hs)
	var frag := _fragment.get_node("FragIcon") as TextureRect
	frag.texture = Icons.vector_icon("icon_fragment")


## V16.6: a main case names the era's history_source_ar. A side case's own real_history
## text is background, not a citation, so it is labelled as background (V13.6).
static func source_line(case_data: Dictionary, era_source: String) -> String:
	var rh: Variant = case_data.get("real_history", {})
	var src := ""
	if rh is Dictionary:
		src = str((rh as Dictionary).get("source_ar", "")).strip_edges()
	if src != "":
		return "\nخلفية تاريخية: %s" % src
	src = era_source.strip_edges()
	return "" if src == "" else "\nالمصدر: %s" % src


func show_for(
	engine: CaseEngine, history_note: String, gives_fragment: bool = true, source: String = ""
) -> void:
	_apply_era_look()
	var culprit_id := str(engine.case_data.get("culprit_id", ""))
	var culprit := str(engine.get_npc(culprit_id).get("name", ""))
	_title.text = "القضية اتحلّت" if gives_fragment else "قضية جانبية اتحلّت"
	_case_title.text = str(engine.case_data.get("title", ""))
	_fragment.visible = gives_fragment
	_culprit.text = culprit
	_motive.text = "الدافع: %s" % str(engine.case_data.get("motive_id", ""))
	var skills := verify_skills(engine, str(engine.case_data.get("era", Icons.era_flavor)))
	_skills.text = "" if skills.is_empty() else "مهارات التحقق: " + " · ".join(skills.slice(0, 2))
	_skills.visible = not skills.is_empty()
	# V24 (owner): no painted portraits in the 3D game
	_portrait.texture = null if Realm3D.enabled() else PortraitArt.texture_for(culprit_id, "calm")
	_portrait.get_parent().visible = _portrait.texture != null
	var st := stats(engine)
	_stars.earned = int(st["stars"])
	_stars.queue_redraw()
	for c in _pills.get_children():
		c.queue_free()
	_pills.add_child(_pill("أدلة %d/%d" % [st["found"], st["key"]], st["found"] >= st["key"]))
	_pills.add_child(_pill("كدب %d/%d" % [st["broken"], st["lies"]], st["broken"] >= st["lies"]))
	var body := ""
	if not gives_fragment:
		body += "ارجع للوحة القضايا (B) واختار قضية تانية.\n\n"
	if history_note.strip_edges() != "":
		body += "من التاريخ\n%s%s" % [history_note.strip_edges(), source_line(engine.case_data, source)]
	label.text = body + "\n\n" + score_text(engine)
	visible = true
	_enter()
	# Play voice for the history note
	if history_note.strip_edges() != "":
		Sound.play_voice(history_note.strip_edges())


func _enter() -> void:
	modulate = Color(1, 1, 1, 0)
	scale = Vector2(0.96, 0.96)
	pivot_offset = size * 0.5
	var tw := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(self, "scale", Vector2.ONE, 0.18)


## V19: the sentencing decision of a later era's main case (data in meta.yaml mercy.decisions).
## Code adds "<era>:asked_mercy" or "<era>:full_penalty"; mercy decides the finale's Witness ending.
func show_sentence(era_id: String, d: Dictionary) -> void:
	if _sentence_row != null:
		_sentence_row.queue_free()
		_sentence_row = null
	if _continue_btn != null:
		_continue_btn.disabled = not d.is_empty()  # the sentence must be chosen first: it decides the finale
		_continue_btn.text = "كمّل ←" if d.is_empty() else "اختار الحكم الأول"
	if d.is_empty():
		return
	label.text = str(d.get("prompt_ar", "")) + "\n\n" + label.text
	label.scroll_to_line(0)
	_sentence_row = HBoxContainer.new()
	_sentence_row.add_theme_constant_override("separation", 8)
	(_footer.get_parent() as Control).add_child(_sentence_row)
	(_footer.get_parent() as Control).move_child(_sentence_row, _footer.get_index())
	var era_skin := Icons.era_flavor
	for pick in [["mercy", "asked_mercy"], ["strict", "full_penalty"]]:
		var b := Button.new()
		b.text = str(d.get("%s_ar" % pick[0], ""))
		b.text_direction = Control.TEXT_DIRECTION_RTL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 10)
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, UIKit.button_box(era_skin, state))
		var key: String = pick[0]
		var flag := "%s:%s" % [era_id, pick[1]]
		b.pressed.connect(func() -> void: choose_sentence(flag, str(d.get("%s_result_ar" % key, ""))))
		_sentence_row.add_child(b)


func choose_sentence(flag: String, result: String) -> void:
	if _continue_btn != null:
		_continue_btn.disabled = false
		_continue_btn.text = "كمّل ←"
	GameState.timeline_manager.add_flag(flag)
	GameState.save_game()
	label.text = "الحكم: %s\n\n%s" % [result, label.text]
	label.scroll_to_line(0)
	Sound.play_sfx("gavel")
	if _sentence_row != null:
		_sentence_row.queue_free()
		_sentence_row = null


## V22 pitch (critical thinking / source verification): the verification skills this player actually used,
## chosen only from engine state: the Forger's out-of-era trace, a broken lie, compared testimonies, examined sources.
static func verify_skills(engine: CaseEngine, era_id: String) -> Array[String]:
	var out: Array[String] = []
	if era_id in GameState.traces:
		out.append("لقيت حاجة مش من عصرها")
	if not engine.broken_lies.is_empty():
		out.append("قارنت شهادة بدليل وكشفت كدبة")
	var npc_clues := 0
	var obj_clues := 0
	for c: Dictionary in engine.case_data.get("clues", []):
		if str(c.get("id", "")) in engine.owned_clues:
			if str(c.get("source", "")) == "npc":
				npc_clues += 1
			else:
				obj_clues += 1
	if npc_clues >= 2:
		out.append("قارنت شهادات الشهود")
	if obj_clues >= 2:
		out.append("فحصت المصادر بنفسك")
	return out


## Numbers behind the pills and stars, computed only from the case data and the engine.
static func stats(engine: CaseEngine) -> Dictionary:
	var key := LearningReport.key_clues(engine)
	var found := 0
	for c in key:
		if c in engine.owned_clues:
			found += 1
	var lies := (engine.case_data.get("lies", []) as Array).size()
	var broken := engine.broken_lies.size()
	return {"found": found, "key": key.size(), "broken": broken, "lies": lies,
		"stars": star_count(found, key.size(), broken, lies)}


## V19 light gamification: a score line on the end card and a line to share.
static func score_text(engine: CaseEngine) -> String:
	var st := stats(engine)
	var t := ""
	if GameState.clock != null:
		t = GameState.clock.clock_text()
	var s := "النتيجة: أدلة %d/%d · كدب مكشوف %d/%d · رحمة %d" % [st["found"], st["key"], st["broken"], st["lies"], GameState.mercy()]
	if t != "":
		s += " · الساعة %s" % t
	s += "\n" + rank_text(st["found"], st["key"], st["broken"], st["lies"])
	s += "\nشاركها: «حلّيت %s في محقق الزمن بـ %d من %d أدلة»" % [str(engine.case_data.get("title", "")), st["found"], st["key"]]
	return s


## Ending grade (from Accuse.attempt) plus a button that opens the educator report (Arabic Markdown).
func show_ending(r: Dictionary) -> void:
	var line := str(r.get("ending_text", ""))
	if line != "":
		_motive.text = "%s\n%s" % [_motive.text, line]
	_report_path = str(r.get("report_path", ""))
	if _report_btn == null:
		_report_btn = Button.new()
		_report_btn.text = "تقرير التعلّم"
		_report_btn.flat = true
		_report_btn.add_theme_font_size_override("font_size", 10)
		_report_btn.add_theme_color_override("font_color", Color(UIKit.GOLD, 0.9))
		_report_btn.pressed.connect(_open_report)
		_footer.add_child(_report_btn)
	_report_btn.visible = _report_path != ""


func _open_report() -> void:
	if not FileAccess.file_exists(_report_path):
		return
	var dlg := AcceptDialog.new()
	dlg.title = "تقرير التعلّم"
	dlg.size = Vector2i(600, 330)  # fits the 640x360 view
	var t := RichTextLabel.new()
	t.text_direction = Control.TEXT_DIRECTION_RTL
	t.custom_minimum_size = Vector2(570, 260)
	t.text = FileAccess.get_file_as_string(_report_path)
	dlg.add_child(t)
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)


## A star for every key clue found, one for every lie broken, one for both together (1-3).
static func star_count(found: int, total: int, broken: int, lies: int) -> int:
	var stars := 1
	if total > 0 and found >= total:
		stars += 1
	if lies > 0 and broken >= lies:
		stars += 1
	return stars


## V19 light gamification: 1-3 stars and a detective title, computed only from the case data.
static func rank_text(found: int, total: int, broken: int, lies: int) -> String:
	var stars := star_count(found, total, broken, lies)
	var titles := ["محقق تحت التمرين", "محقق شاطر", "محقق الزمن"]
	return "الرتبة: %s (نجوم %d/3)" % [titles[stars - 1], stars]  # Cairo has no star glyph
