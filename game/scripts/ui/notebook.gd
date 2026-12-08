class_name Notebook
extends PanelContainer
## Detective notebook: clues, recorded statements (marked when broken), known facts.

signal accuse_requested
signal closed

var web: EvidenceWeb

const PAGE_COLOR := Color("e8d5a3")
const PAGE_INK := Color("2b1d0e")

var quest_scroll: QuestScroll
var text: RichTextLabel  ## right page: quests, statements, facts
var clue_list: VBoxContainer  ## left page: pinned papyrus clue cards
var accuse_btn: Button
var side_panel: SideCasePanel
var _engine: CaseEngine


func _init() -> void:
	visible = false
	position = Vector2(60, 56)
	custom_minimum_size = Vector2(520, 290)
	theme = UIKit.compact_theme()
	add_theme_stylebox_override("panel", cover_box())
	var v := VBoxContainer.new()
	add_child(v)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pages := HBoxContainer.new()
	pages.layout_direction = Control.LAYOUT_DIRECTION_RTL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pages)
	var right_page := _page_panel()
	pages.add_child(right_page)
	# V19: the right page scrolls as a whole, so a bigger text size never pushes the book off screen
	var rscroll := ScrollContainer.new()
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rscroll.custom_minimum_size = Vector2(235, 0)
	right_page.add_child(rscroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(rv)
	quest_scroll = QuestScroll.new()
	rv.add_child(quest_scroll)
	text = RichTextLabel.new()
	text.text_direction = Control.TEXT_DIRECTION_RTL
	text.custom_minimum_size = Vector2(225, 0)
	text.fit_content = true
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("default_color", PAGE_INK)
	rv.add_child(text)
	var spine := ColorRect.new()  # the book's centre fold
	spine.color = Color("4a2f14")
	spine.custom_minimum_size = Vector2(6, 0)
	pages.add_child(spine)
	var left_page := _page_panel()
	pages.add_child(left_page)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(235, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_page.add_child(scroll)
	clue_list = VBoxContainer.new()
	clue_list.layout_direction = Control.LAYOUT_DIRECTION_RTL
	clue_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(clue_list)
	var row := HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(row)
	accuse_btn = Button.new()
	accuse_btn.text = "اتهم"
	accuse_btn.pressed.connect(func() -> void: accuse_requested.emit())
	row.add_child(accuse_btn)
	var close := Button.new()
	close.text = "قفل"
	close.pressed.connect(hide_book)
	row.add_child(close)
	var cases_btn := Button.new()
	cases_btn.text = "أسئلة الناس"
	cases_btn.pressed.connect(func() -> void: side_panel.open(GameState.current_era))
	row.add_child(cases_btn)
	var web_btn := Button.new()
	web_btn.text = "الشبكة"
	web_btn.pressed.connect(func() -> void: web.open(GameState.engine))
	row.add_child(web_btn)
	var web_layer := CanvasLayer.new()  # above NavOverlay (49) so the web never sits under nav chrome
	web_layer.layer = 60
	add_child(web_layer)
	web = EvidenceWeb.new()
	web_layer.add_child(web)
	side_panel = SideCasePanel.new()
	side_panel.position = Vector2(20, 20)
	side_panel.solved_case.connect(func(_id: String) -> void: _refresh_current())
	add_child(side_panel)


## Leather cover around the two pages (opaque).
static func cover_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("3b2410")
	sb.border_color = UIKit.GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	return sb


## One opaque parchment page.
static func page_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAGE_COLOR
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(8)
	return sb


## A clue pinned to the page: papyrus card with a red pinned top edge (opaque).
static func clue_card_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f6e7b8")
	sb.border_color = Color("a23b2a")
	sb.set_border_width_all(1)
	sb.border_width_top = 5
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(6)
	return sb


func _page_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", page_box())
	return p


func _add_clue_card(clue_text: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", clue_card_box())
	var l := Label.new()
	l.text = clue_text
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(205, 0)
	l.add_theme_color_override("font_color", PAGE_INK)
	card.add_child(l)
	clue_list.add_child(card)


func hide_book() -> void:
	if visible:
		_page_sound()
	visible = false
	closed.emit()


func _refresh_current() -> void:
	if _engine != null:
		refresh(_engine)


func refresh(engine: CaseEngine) -> void:
	_engine = engine
	var lines: PackedStringArray = []
	lines.append("%s" % str(engine.case_data.get("title", "")))
	lines.append("")
	quest_scroll.show_quests(engine)
	lines.append("ملخّص:")
	lines.append(Hints.summary(engine))
	lines.append("")
	lines.append("أقوال مسجّلة:")
	for s: Dictionary in engine.recorded_statements:
		var lie := engine.get_lie(s["lie_id"])
		var broken := " [+] كذب مكشوف" if s["lie_id"] in engine.broken_lies else ""
		lines.append(
			"• %s: «%s»%s" % [str(engine.get_npc(s["npc_id"]).get("name", "")), lie.get("false_statement", ""), broken]
		)
	lines.append("")
	lines.append("معلومات:")
	for fid in engine.unlocked_facts:
		for f: Dictionary in engine.case_data.get("facts", []):
			if f["id"] == fid:
				lines.append("• %s" % str(f["text"]))
	lines.append("")
	lines.append("المصادر (التاريخ الحقيقي):")
	var rh: Dictionary = engine.case_data.get("real_history", {})
	if not rh.is_empty():
		lines.append("• %s: %s" % [str(rh.get("title_ar", "")), str(rh.get("source_ar", ""))])
	for e: Dictionary in Codex.ENTRIES:
		if str(e.get("era", "")) == str(engine.era_id) and Codex.source_of(str(e["id"])) != "":
			lines.append("• %s: %s" % [str(e["title"]), Codex.source_of(str(e["id"]))])
	lines.append("الحبكة والأشخاص خيال؛ كل معلومة تاريخية لها مصدر هنا.")
	lines.append("")
	lines.append("آثار المزوّر (%d/3):" % GameState.traces.size())
	for tera: String in GameState.traces:
		var tr := GameState.meta.trace_for(tera)
		lines.append("• %s: %s" % [str(tr.get("title_ar", "")), str(tr.get("text_ar", ""))])
	if GameState.traces.is_empty():
		lines.append("• لسه ما لقيتش أثر. دوّر حوالين مكان البداية.")
	lines.append("")
	lines.append(GameState.rumors.board_text(GameState.current_era))
	lines.append("")
	if not GameState.badges.unlocked.is_empty():  # V20
		lines.append("إنجازاتك (%d/%d):" % [GameState.badges.unlocked.size(), Achievements.DEFS.size()])
		for b in Achievements.lines(GameState.badges.unlocked):
			lines.append("• " + b)
		lines.append("")
	var sq := GameState.smart.count_in(GameState.current_era)
	if sq.y > 0:  # V20: bonus facts from questions the player typed
		lines.append("أسئلة ذكية (%d/%d) — اكتب سؤالك بنفسك عن حياة كل شخصية:" % [sq.x, sq.y])
		for n: String in GameState.smart.notes(GameState.current_era):
			lines.append("• " + n)
		lines.append("")
	lines.append(GameState.side_cases.text_for(GameState.current_era, GameState.timeline_manager.get_flags()))
	text.text = "\n".join(lines)
	for c in clue_list.get_children():
		c.queue_free()
	for cid in engine.owned_clues:
		_add_clue_card(str(engine.get_clue(cid).get("text", cid)))
	if engine.owned_clues.is_empty():
		_add_clue_card("لسه مفيش أدلة. كلّم الناس وافحص الحاجات، وكل دليل هيتعلّق هنا.")


func open_web() -> void:
	if _engine != null:
		web.open(_engine)
	elif GameState.engine != null:
		web.open(GameState.engine)


func toggle(engine: CaseEngine) -> void:
	if visible:
		hide_book()
	else:
		refresh(engine)
		visible = true
		_page_sound()


func _page_sound() -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and DisplayServer.get_name() != "headless":
		(loop as SceneTree).root.get_node("Sound").play_sfx("page")
