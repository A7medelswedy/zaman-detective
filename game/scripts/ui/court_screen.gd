class_name CourtScreen
extends PanelContainer
## The Court screen (V3.2, 2.0 in V3.8): the player argues as prosecution or defense.
## All rulings come from CourtEngine (code); the text shown is data (law_ar / reason_ar / text_ar).
## Built in code like PickModal. Rows: swear a witness, present a clue, argue a loophole,
## cross-examine numbered statements (press / present a clue against it), object (defense).

signal closed
signal ruled(verdict: Dictionary)

var court: CourtEngine
var log_label: Label
var witness_dd: OptionButton
var clue_dd: OptionButton
var loophole_dd: OptionButton
var statement_dd: OptionButton
var exhibit_dd: OptionButton
var switch_btn: Button
var _rows: Dictionary = {}  # name -> row Control (shown/hidden by role)
var _witness_ids: Array[String] = []
var _clue_ids: Array[String] = []
var _loophole_ids: Array[String] = []
var _statement_ids: Array[String] = []
var _exhibit_ids: Array[String] = []
var _case: Dictionary = {}
var _engine: CaseEngine
var _keys: Array[String] = []
var _key_idx: int = 0
var _items: ItemEngine


func _init() -> void:
	visible = false
	position = Vector2(40, 8)
	custom_minimum_size = Vector2(560, 340)
	theme = UIKit.compact_theme()
	# V22 design: the same card as the end card (dark well, gold frame, era-coloured header band)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("17120d")
	bg.set_border_width_all(2)
	bg.border_color = UIKit.GOLD
	bg.set_corner_radius_all(10)
	bg.set_content_margin_all(0)
	bg.shadow_color = Color(0, 0, 0, 0.6)
	bg.shadow_size = 10
	add_theme_stylebox_override("panel", bg)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)
	add_child(outer)
	_header = PanelContainer.new()
	outer.add_child(_header)
	var hrow := HBoxContainer.new()  # LTR row + right-aligned title = the title sits on the right
	_header.add_child(hrow)
	var heading := UIKit.title_label("ساحة المحكمة")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("fff3d6"))
	hrow.add_child(heading)
	var pad := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(pad)
	var v := VBoxContainer.new()
	pad.add_child(v)
	switch_btn = Button.new()
	switch_btn.text = "بدّل القضية"
	switch_btn.pressed.connect(_on_switch)
	_apply_header("")
	var log_scroll := ScrollContainer.new()
	log_scroll.custom_minimum_size = Vector2(540, 72)
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var well := StyleBoxFlat.new()
	well.bg_color = Color("0f0c09")
	well.border_color = Color(UIKit.GOLD, 0.25)
	well.set_border_width_all(1)
	well.set_corner_radius_all(6)
	well.set_content_margin_all(6)
	log_scroll.add_theme_stylebox_override("panel", well)
	log_label = Label.new()
	log_label.text_direction = Control.TEXT_DIRECTION_RTL
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.add_child(log_label)
	v.add_child(log_scroll)
	witness_dd = _row(v, "swear", "حلّف شاهد", _on_swear)
	statement_dd = _row(v, "statement_pick", "اضغط على البيان", _on_press)
	_row_button(statement_dd, "قدّم الدليل على البيان", _on_contradict)
	clue_dd = _row(v, "clue", "قدّم دليل", _on_present)
	exhibit_dd = _row(v, "exhibit", "اعترض على دليل الادعاء", _on_object)
	loophole_dd = _row(v, "loophole", "ادفع بثغرة قانونية", _on_loophole)
	var bottom := HBoxContainer.new()
	bottom.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(bottom)
	var verdict_btn := Button.new()
	verdict_btn.text = "اطلب الحكم"
	verdict_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := StyleBoxFlat.new()
	vb.bg_color = Color("5a3d12")
	vb.border_color = UIKit.GOLD
	vb.set_border_width_all(2)
	vb.set_corner_radius_all(8)
	vb.set_content_margin_all(5)
	verdict_btn.add_theme_stylebox_override("normal", vb)
	var vh := vb.duplicate() as StyleBoxFlat
	vh.bg_color = Color("7a5418")
	verdict_btn.add_theme_stylebox_override("hover", vh)
	verdict_btn.add_theme_stylebox_override("focus", vh)
	verdict_btn.pressed.connect(_on_verdict)
	bottom.add_child(verdict_btn)
	var close_btn := Button.new()
	close_btn.text = "قفل"
	close_btn.pressed.connect(close)
	bottom.add_child(close_btn)
	bottom.add_child(switch_btn)


var _header: PanelContainer


func _apply_header(era_id: String) -> void:
	var sk: Dictionary = UIKit.skin(era_id if era_id != "" else Icons.era_flavor)
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(sk["accent"])
	hs.border_color = Color(sk["edge"])
	hs.border_width_bottom = 2
	hs.corner_radius_top_left = 9
	hs.corner_radius_top_right = 9
	hs.content_margin_left = 12
	hs.content_margin_right = 12
	hs.content_margin_top = 4
	hs.content_margin_bottom = 4
	_header.add_theme_stylebox_override("panel", hs)


func _row(parent: Control, row_name: String, label: String, cb: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := Button.new()
	b.text = label
	b.pressed.connect(cb)
	row.add_child(b)
	row.add_child(ob)
	parent.add_child(row)
	_rows[row_name] = row
	return ob


func _row_button(ob: OptionButton, label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.pressed.connect(cb)
	ob.get_parent().add_child(b)


## Returns false when the case has no trial. Cases with a defense_trial get a switch button.
func open_for(engine: CaseEngine, items: ItemEngine = null) -> bool:
	_engine = engine
	_items = items
	_case = engine.case_data
	_keys.clear()
	for k in ["trial", "defense_trial"]:
		if _case.has(k):
			_keys.append(k)
	if _keys.is_empty():
		return false
	_key_idx = 0
	_apply_header("")
	_start()
	visible = true
	return true


func _start() -> void:
	var coerced: Array = _items.coerced_npcs if _items else []
	var forged: Array = _items.detected_forged if _items else []
	court = CourtEngine.from_case(_case, _engine.owned_clues, _keys[_key_idx], coerced, forged)
	switch_btn.visible = _keys.size() > 1
	_fill(witness_dd, _witness_ids, _witnesses())
	var clues: Array = []
	for id in _engine.owned_clues:
		clues.append({"id": id, "text": _short(str(_engine.get_clue(id).get("text", id)), 50)})
	_fill(clue_dd, _clue_ids, clues)
	if clues.is_empty():
		clue_dd.add_item("لسه مفيش أدلة — اسأل الشهود وافحص المكان الأول")
	for b in clue_dd.get_parent().get_children():
		if b is Button and b != clue_dd:
			(b as Button).disabled = clues.is_empty()
	var loops: Array = []
	for l: Dictionary in court.trial.get("loopholes", []):
		loops.append({"id": l["id"], "text": _short(str(l.get("text_ar", l["id"])), 40)})
	_fill(loophole_dd, _loophole_ids, loops)
	var sts: Array = []
	var n := 1
	for st: Dictionary in court.statements():
		sts.append({"id": st["id"], "text": "%d) %s: %s" % [n, _npc_name(str(st.get("witness", ""))), _short(str(st.get("text_ar", "")), 40)]})
		n += 1
	_fill(statement_dd, _statement_ids, sts)
	var exs: Array = []
	for ex: Dictionary in court.trial.get("prosecution_evidence", []):
		exs.append({"id": ex["id"], "text": _short(str(ex.get("text_ar", ex["id"])), 45)})
	_fill(exhibit_dd, _exhibit_ids, exs)
	_rows["statement_pick"].visible = not sts.is_empty()
	_rows["exhibit"].visible = court.is_defense() and not exs.is_empty()
	court.open_session()
	var side := "أنت الدفاع عن: %s" % _npc_name(str(court.trial.get("charge", {}).get("accused_id", ""))) \
		if court.is_defense() else "أنت الادّعاء"
	var opening := ""
	var judge: Dictionary = court.trial.get("judge", {})
	if not judge.is_empty():  # V24: the judge opens the session in their own words
		opening = "%s: «%s»\n\n" % [_npc_name(str(judge.get("npc", ""))), str(judge.get("ask_ar", ""))]
	log_label.text = opening + "%s — %s\nالتهمة: %s | الأخطاء المسموحة: %d\nالمطلوب: قدّم أدلتك، وبعدين اطلب الحكم.\n\n%s" % [
		court.trial.get("court_ar", ""), side, court.trial.get("charge", {}).get("offense_ar", ""),
		court.max_strikes(), court.trial.get("law_ar", "")
	]


func _on_switch() -> void:
	_key_idx = (_key_idx + 1) % _keys.size()
	_start()


func _npc_name(id: String) -> String:
	for n: Dictionary in _case.get("npcs", []):
		if n["id"] == id:
			return str(n.get("name", id))
	var t := PortraitArt.role_title(id)  # V24: a judge from another case of the era (e.g. the qadi)
	return {"qadi_ibrahim": "القاضي إبراهيم", "kabo": "كابو", "khenti": "خنتي", "senenmut": "سننموت", "nassim": "نسيم"}.get(id, t if t != "" else id)


func _witnesses() -> Array:
	var out: Array = []
	for n: Dictionary in _case.get("npcs", []):
		out.append({"id": n["id"], "text": str(n.get("name", n["id"]))})
	return out


func _fill(ob: OptionButton, ids: Array[String], items: Array) -> void:
	ob.clear()
	ids.clear()
	for it: Dictionary in items:
		ob.add_item(str(it["text"]))
		ids.append(str(it["id"]))


## Cut at a word boundary and mark the cut.
static func _short(t: String, n: int) -> String:
	if t.length() <= n:
		return t
	var cut := t.left(n)
	var space := cut.rfind(" ")
	return (cut.left(space) if space > 0 else cut).rstrip("،,.؛ ") + "…"


## CourtEngine errors are English developer text; the player reads Egyptian Arabic.
static func error_ar(e: String) -> String:
	if e.begins_with("procedure:"):
		var need := e.get_slice("'", 1)
		var what: String = {"open": "تفتح الجلسة", "oath": "تحلّف شاهد", "evidence": "تقدّم دليل",
			"cross": "تناقش الأقوال", "argument": "تترافع"}.get(need, "تكمّل الخطوة اللي قبلها")
		return "حسب الإجراءات لازم %s الأول." % what
	if e == "you do not hold this clue":
		return "الدليل ده مش معاك."
	return "مينفعش تعمل كده دلوقتي."


func _say(t: String) -> void:
	log_label.text = t


func _strikes_line() -> String:
	return "\nالأخطاء: %d/%d" % [court.strikes, court.max_strikes()]


func _on_swear() -> void:
	if _witness_ids.is_empty():
		return
	var r := court.swear(_witness_ids[witness_dd.selected])
	_say("اتحلّف: %s" % witness_dd.get_item_text(witness_dd.selected) if r["ok"] else error_ar(str(r["error"])))


func _on_present() -> void:
	if _clue_ids.is_empty():
		return
	var r := court.present(_clue_ids[clue_dd.selected])
	if not r["ok"]:
		_say(error_ar(str(r["error"])))
	elif r["admitted"]:
		_say("المحكمة قبلت الدليل. ناقص: %d عنصر." % court.unproven_elements().size())
	else:
		_say("المحكمة رفضت الدليل: %s" % r["reason"])


func _on_press() -> void:
	if _statement_ids.is_empty():
		return
	var r := court.press(_statement_ids[statement_dd.selected])
	_say(str(r["text_ar"]) if r["ok"] else error_ar(str(r["error"])))


## Present the clue selected in the clue list against the selected statement. The clue list is
## filled for both roles; it is only hidden for the defense row layout, so use it directly.
func _on_contradict() -> void:
	if _statement_ids.is_empty() or _clue_ids.is_empty():
		return
	var r := court.contradict(_statement_ids[statement_dd.selected], _clue_ids[clue_dd.selected])
	if not r["ok"]:
		_say(error_ar(str(r["error"])))
		Sound.play_sfx("wrong")  # V12.7: a rejected move was silent
	else:
		_say(str(r["text_ar"]) + _strikes_line())
		_celebrate(bool(r["broken"]))
		_auto_verdict_if_lost()


func _on_object() -> void:
	if _exhibit_ids.is_empty():
		return
	var r := court.object_to(_exhibit_ids[exhibit_dd.selected])
	if not r["ok"]:
		_say(error_ar(str(r["error"])))
		Sound.play_sfx("wrong")
	else:
		_say(str(r["text_ar"]) + _strikes_line())
		_celebrate(bool(r["sustained"]))
		_auto_verdict_if_lost()


## The red objection banner is only for a move that worked; a wrong one shakes and buzzes.
func _celebrate(won: bool) -> void:
	if won:
		Sound.play_sfx("objection")
		Juice.objection(self)
	else:
		Sound.play_sfx("wrong")
		Juice.shake(self, 2.0, 0.2)


func _on_loophole() -> void:
	if _loophole_ids.is_empty():
		return
	var r := court.argue_loophole(_loophole_ids[loophole_dd.selected])
	_say(str(r["text_ar"]) if r["ok"] else error_ar(str(r["error"])))


func _auto_verdict_if_lost() -> void:
	if court.strikes >= court.max_strikes():
		_on_verdict()


func _on_verdict() -> void:
	var v := court.verdict()
	var text := {
		"convicted": "الحكم: إدانة. كل عناصر التهمة ثابتة بدليل مقبول.",
		"dismissed": "الحكم: القضية اتشطبت بثغرة قانونية.",
		"insufficient": "الحكم: الأدلة مش كفاية (%d عنصر ناقص)." % v["missing"].size(),
		"acquitted": "الحكم: براءة! الدفاع هدّ كل عناصر الدعوى.",
	}
	if court.is_defense() and v["outcome"] == "convicted":
		text["convicted"] = "الحكم: المحكمة أدانت البريء. الدعوى لسه قايمة (%d عنصر)." % v["missing"].size()
	var verdict_text := str(text[v["outcome"]])
	if v["path"] == "strikes":
		verdict_text = "الحكم: خلصت الأخطاء المسموحة، والقضية ضاعت منك."
	var shown := verdict_text
	for element: Dictionary in court.trial.get("elements", []):
		if str(element.get("id", "")) in v["missing"] and element.has("text_ar"):
			shown += "\n• %s" % element["text_ar"]
	if v["outcome"] == "convicted" and not court.is_defense():
		shown += "\nالمحكمة اقتنعت بالأدلة. دلوقتي سمّي الجاني ودافعه."  # V24: era_scene opens the accusation next
	_say(shown)
	# V12.7: the gavel lands first, then the verdict is read (they started together and the hit masked the
	# first word)
	Sound.play_sfx("gavel")
	Juice.shake(self, 4.0, 0.25)
	_gavel_slam()
	get_tree().create_timer(0.45).timeout.connect(Sound.play_voice.bind(verdict_text))  # bound to the autoload: safe if this screen closes
	ruled.emit(v)


## Gavel slam: a "⚖" glyph drops in big, hits (squash) and fades. Skipped headless.
func _gavel_slam() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var g := Label.new()
	g.text = "!"
	g.add_theme_font_size_override("font_size", 72)
	g.add_theme_color_override("font_color", Color(0.95, 0.8, 0.35))
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)
	g.size = Vector2(80, 90)
	g.pivot_offset = g.size / 2.0
	g.position = (size - g.size) / 2.0
	g.scale = Vector2(3, 3)
	g.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(g, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(g, "modulate:a", 1.0, 0.14)
	tw.tween_property(g, "scale", Vector2(1.25, 0.8), 0.06)
	tw.tween_property(g, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.5)
	tw.tween_property(g, "modulate:a", 0.0, 0.4)
	tw.tween_callback(g.queue_free)


func close() -> void:
	visible = false
	closed.emit()
