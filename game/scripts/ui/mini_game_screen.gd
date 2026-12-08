class_name MiniGameScreen
extends PanelContainer
## V3.9: optional mini-games screen (key G). Rules live in MiniGames (code); this is only UI.

signal closed

var minis: MiniGames
var _engine: CaseEngine
var _items: ItemEngine
var _era: String = ""
var _body: VBoxContainer
var _log: Label
var _game_id: String = ""
var _senet: MiniGames.Senet
var _bones: MiniGames.Knucklebones
var _deben: Dictionary = {}
var _deben_pick: Array = []
var _papyrus_order: Array = []
var _seed: int = 1


func _init() -> void:
	visible = false
	position = Vector2(60, 34)
	custom_minimum_size = Vector2(520, 318)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.055, 0.12, 0.96)
	sb.border_color = Color("c9a24a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	add_child(v)
	_log = Label.new()
	_log.text_direction = Control.TEXT_DIRECTION_RTL
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.custom_minimum_size = Vector2(500, 60)
	_log.add_theme_color_override("font_color", Color("e8dfc8"))
	v.add_child(_log)
	_body = VBoxContainer.new()
	_body.layout_direction = Control.LAYOUT_DIRECTION_RTL
	v.add_child(_body)
	var close_btn := Button.new()
	close_btn.text = "قفل"
	_style_btn(close_btn)
	close_btn.pressed.connect(close)
	v.add_child(close_btn)


func open_for(m: MiniGames, engine: CaseEngine, items: ItemEngine, era_id: String, seed_value: int = 0) -> void:
	minis = m
	_engine = engine
	_items = items
	_era = era_id
	_seed = seed_value if seed_value != 0 else int(Time.get_ticks_msec())
	visible = true
	_menu()


func close() -> void:
	visible = false
	closed.emit()


func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()
		_body.remove_child(c)


func _style_btn(b: Button) -> void:
	var mk := func(bg: Color, edge: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = edge
		s.set_border_width_all(1)
		s.set_corner_radius_all(8)
		s.set_content_margin_all(6)
		return s
	b.add_theme_stylebox_override("normal", mk.call(Color("1c1630"), Color("6b5a2e")))
	b.add_theme_stylebox_override("hover", mk.call(Color("2a2244"), Color("c9a24a")))
	b.add_theme_stylebox_override("pressed", mk.call(Color("141024"), Color("c9a24a")))
	b.add_theme_color_override("font_color", Color("f0e6cf"))
	b.add_theme_color_override("font_hover_color", Color("fff6dd"))
	b.custom_minimum_size = Vector2(0, 30)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	_style_btn(b)
	b.pressed.connect(cb)
	_body.add_child(b)
	return b


func _menu() -> void:
	_clear()
	_game_id = ""
	var ids := MiniGames.games_for(_era)
	_log.text = "ألعاب اختيارية — الفوز بيزوّد ثقة الناس فيك." if not ids.is_empty() else "مفيش ألعاب في العصر ده."
	for id in ids:
		var tag := " [+]" if minis.played.get(id, "") == "won" else ""
		_btn(str(MiniGames.GAMES[id]["name_ar"]) + tag, _start.bind(id))


func _start(id: String) -> void:
	_game_id = id
	_clear()
	_log.text = str(MiniGames.GAMES[id]["intro_ar"])
	match id:
		"senet":
			_senet = MiniGames.Senet.new(_seed)
			_senet_ui()
		"knucklebones":
			_bones = MiniGames.Knucklebones.new(_seed)
			_bones_ui()
		"deben":
			_deben = MiniGames.deben_puzzle(_seed % 3)
			_deben_pick = []
			_deben_ui()
		"papyrus":
			_papyrus_order = []
			_papyrus_ui()


func _end(won: bool) -> void:
	var r := minis.finish(_game_id, won, _engine, _items)
	_clear()
	if won:
		_log.text = "كسبت! ثقة +%d، فلوس +%d" % [r["trust"], r["coins"]]
	else:
		_log.text = "خسرت المرة دي. جرّب تاني."
	_btn("رجوع", _menu)


# --- Senet
func _senet_ui() -> void:
	_clear()
	var s := _senet
	if s.winner() >= 0:
		_end(s.winner() == 0)
		return
	if s.turn == 1:
		s.throw()
		var c := s.npc_choice()
		if c >= 0:
			s.play(1, c)
		else:
			s.pass_turn()
		_senet_ui()
		return
	s.throw()
	_log.text = "رميت: %d | عندك %s | الخصم %s" % [s.roll, str(s.pawns[0]), str(s.pawns[1])]
	var moves := s.legal_moves(0)
	if moves.is_empty():
		_btn("مفيش حركة — عدّي", func() -> void:
			s.pass_turn()
			_senet_ui())
	for i in moves:
		_btn("حرّك الحجر %d" % (i + 1), func() -> void:
			s.play(0, i)
			_senet_ui())


# --- Knucklebones
func _bones_ui() -> void:
	_clear()
	var b := _bones
	if b.is_over():
		_end(b.winner() == 0)
		return
	if b.turn == 1:
		b.throw()
		var c := b.npc_choice()
		if c < 0:
			b.turn = 0
		else:
			b.place(1, c)
		_bones_ui()
		return
	b.throw()
	_log.text = "رميت: %d | نقطتك %d | نقطته %d" % [b.roll, b.score(0), b.score(1)]
	var placed := false
	for c in 3:
		if b.can_place(0, c):
			placed = true
			_btn("ضع في العمود %d %s" % [c + 1, str(b.grids[0][c])], func() -> void:
				b.place(0, c)
				_bones_ui())
	if not placed:
		b.turn = 1
		_bones_ui()


# --- Deben
func _deben_ui() -> void:
	_clear()
	var total := 0
	for i: int in _deben_pick:
		total += int(_deben["weights"][i])
	_log.text = "الهدف %d دبن | على الميزان %d" % [_deben["target"], total]
	for i in _deben["weights"].size():
		var mark := "* " if i in _deben_pick else ""
		_btn("%s%d دبن" % [mark, _deben["weights"][i]], func() -> void:
			if i in _deben_pick:
				_deben_pick.erase(i)
			else:
				_deben_pick.append(i)
			_deben_ui())
	_btn("وازن", func() -> void:
		if MiniGames.deben_check(_deben, _deben_pick):
			_end(true)
		else:
			_log.text = "الميزان مش متعادل."
			_deben_pick = []
			_deben_ui())


# --- Papyrus
func _papyrus_ui() -> void:
	_clear()
	var text := ""
	for id: String in _papyrus_order:
		for f: Dictionary in MiniGames.PAPYRUS_FRAGMENTS:
			if f["id"] == id:
				text += str(f["text_ar"]) + " … "
	_log.text = "رتّب الأجزاء: " + text
	var order := MiniGames.PAPYRUS_FRAGMENTS.duplicate()
	# fixed shuffled presentation so the UI is deterministic
	order.reverse()
	for f: Dictionary in order:
		if f["id"] in _papyrus_order:
			continue
		_btn("%s [%s>%s]" % [f["text_ar"], f["left"], f["right"]], func() -> void:
			_papyrus_order.append(f["id"])
			if _papyrus_order.size() == MiniGames.PAPYRUS_FRAGMENTS.size():
				_end(MiniGames.papyrus_check(_papyrus_order))
			else:
				_papyrus_ui())
