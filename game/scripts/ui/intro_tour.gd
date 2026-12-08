class_name IntroTour
extends CanvasLayer
## First-run guided tour: four short Arabic cards that explain the game, then the step-by-step
## mission (Tutorial) starts. Skippable with Esc, Enter or the skip button; shown once per install.
## The worked example is the first case itself: move, talk, ask, find a clue, open the case board,
## confront a lie with that clue, then accuse.

const FLAG := "user://tour_done"
const CARDS: Array[Dictionary] = [
	{"title": "أهلاً يا محقق الزمن", "body": "تسافر لثلاث عصور: ما قبل التاريخ، مصر الفرعونية، والقاهرة الفاطمية. في كل عصر لغز، وأنت اللي تكشفه."},
	{"title": "إزاي تحقق", "body": "كلّم الناس (E)، افحص الأماكن، وجمّع الأدلة. الناس بيكذبوا. الدليل الصح هو اللي يكسر الكدبة."},
	{"title": "التاريخ حقيقي", "body": "الحبكة خيال، لكن حياة العصر حقيقية. لو لقيت حاجة ما كانتش موجودة وقتها، ده أثر المزوّر. كل معلومة تاريخية ليها مصدر في الدفتر."},
	{"title": "مهمتك الأولى", "body": "هنمشي معاك خطوة خطوة: اتحرك، كلّم شخص، اسأله، هات دليل، افتح الدفتر N، واجه كدبة، واتهم. تقدر تتخطى بـ T في أي وقت."},
]

const STORY: Array[Dictionary] = [
	{"id": "intro_v19_01", "t": "في الأرشيف، الورق مش بيتحرق. الورق بيتعدّل.", "d": 4.5, "ph": 0},
	{"id": "intro_v19_02", "t": "حبر لسه مبلول على وثيقة عمرها ألف سنة.", "d": 4.0, "ph": 1},
	{"id": "intro_v19_03", "t": "اللي كتبها مش عايز يسرق حاجة... عايز يغيّر حاجة.", "d": 4.5, "ph": 2},
	{"id": "intro_v19_04", "t": "البوابة اتشقّت، والأمين مالحقش يوقفه.", "d": 4.0, "ph": 4},
	{"id": "intro_v19_05", "t": "وانت وقعت في النص.", "d": 3.5, "ph": 4},
	{"id": "intro_05", "t": "هنا يبدأ عملك. أنت محقق الزمن.", "d": 3.5},
	{"id": "intro_06", "t": "ثلاثة عصور. ثلاث جرائم. ومزوِّر واحد يعبث بالتاريخ.", "d": 4.0},
	{"id": "intro_07", "t": "اسمع الناس، وافحص الأثر، ولا تصدّق إلا ما يسنده الدليل.", "d": 4.0},
	{"id": "intro_08", "t": "فالتاريخ الحقيقي لا يُخدع بالكلام.", "d": 3.5},
]
const VOICE_DIR := "res://assets/audio/voice/intro/"
var _story_i := -1
var _story_on := true
var _sub: Label
var _bars: Array[ColorRect] = []
var _voice := AudioStreamPlayer.new()
var _i := 0
var _dim: ColorRect
var _scene: IntroScene
var _panel: PanelContainer
var _title: Label
var _body: Label
var _next: Button
var _prog: Label


static func will_show() -> bool:
	return not (FileAccess.file_exists(FLAG) or OS.get_environment("ZAMAN_NO_TOUR") != "")


static func maybe_show(parent: Node) -> void:
	if not will_show():
		return
	var t := IntroTour.new()
	parent.add_child(t)


func _ready() -> void:
	layer = 100
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 260)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1f1913")
	sb.border_color = Color("c9a24a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	# top-left anchors (default): position is the panel's corner in the 640x360 UI viewport
	panel.custom_minimum_size = Vector2(520, 260)
	panel.size = Vector2(520, 260)
	panel.position = Vector2(60, 50)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color("f2c660"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_body = Label.new()
	_body.add_theme_font_size_override("font_size", 14)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.custom_minimum_size = Vector2(470, 110)
	box.add_child(_body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_next = Button.new()
	_next.pressed.connect(_advance)
	row.add_child(_next)
	var skip := Button.new()
	skip.text = "تخطّي الجولة (Esc)"
	skip.pressed.connect(_finish)
	row.add_child(skip)
	_prog = Label.new()
	_prog.add_theme_font_size_override("font_size", 11)
	_prog.add_theme_color_override("font_color", Color("c9a24a"))
	_prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_prog)
	_show()
	get_tree().paused = false
	panel.visible = false
	_dim = dim
	_dim.color = Color(0, 0, 0, 1.0)
	_scene = IntroScene.new()
	_scene.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)
	move_child(_scene, 1)
	for k in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.anchor_left = 0.0
		b.anchor_right = 1.0
		b.offset_left = 0.0
		b.offset_right = 0.0
		if k == 0:
			b.anchor_top = 0.0
			b.anchor_bottom = 0.0
			b.offset_top = 0.0
			b.offset_bottom = 40.0
		else:
			b.anchor_top = 1.0
			b.anchor_bottom = 1.0
			b.offset_top = -40.0
			b.offset_bottom = 0.0
		add_child(b)
		_bars.append(b)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 20)
	_sub.add_theme_color_override("font_color", Color("f2e6c8"))
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))  # readable over any intro frame
	_sub.add_theme_constant_override("outline_size", 8)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.z_index = 10
	_sub.anchor_left = 0.05
	_sub.anchor_right = 0.95
	_sub.anchor_top = 1.0
	_sub.anchor_bottom = 1.0
	_sub.offset_left = 0.0
	_sub.offset_right = 0.0
	_sub.offset_top = -95.0
	_sub.offset_bottom = -50.0
	add_child(_sub)
	add_child(_voice)
	_panel = panel
	var dbg := OS.get_environment("ZAMAN_TOUR_START")
	if dbg != "":
		_story_i = int(dbg) - 1
	_next_line()


func _next_line() -> void:
	_story_i += 1
	if not _story_on or _story_i >= STORY.size():
		_end_story()
		return
	var line: Dictionary = STORY[_story_i]
	if line.has("ph") and _scene != null:
		_scene.set_phase(int(line["ph"]))
		_scene.visible = true
	elif _scene != null and _story_i >= 4:
		_scene.visible = false
	_sub.text = str(line["t"])
	_sub.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_sub, "modulate:a", 1.0, 0.25)
	# the dim lifts slowly: a dark museum hall that gradually reveals the game world behind
	create_tween().tween_property(_dim, "color:a", 0.0 if _scene != null and _scene.visible else maxf(0.45, 1.0 - 0.07 * _story_i), 2.0)
	var dur := float(line["d"])
	var path := VOICE_DIR + str(line["id"]) + ".ogg"
	if ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.volume_db = Sound.effective_db(Sound.voice_volume)
		VoiceGate.claim(_voice)
		_voice.play()
		VoiceGate.shape(_voice)
		dur = maxf(dur, _voice.stream.get_length() + 0.5)
	var t := get_tree().create_timer(dur)
	var my := _story_i
	t.timeout.connect(func(): if _story_on and my == _story_i: _next_line())


func _end_story() -> void:
	_story_on = false
	VoiceGate.fade_stop(_voice)
	for b in _bars:
		b.visible = false
	_sub.visible = false
	if _scene != null:
		_scene.visible = false
	_dim.color = Color(0, 0, 0, 0.72)
	_panel.visible = true


func _show() -> void:
	var c: Dictionary = CARDS[_i]
	_title.text = str(c["title"])
	_body.text = str(c["body"])
	_next.text = "ابدأ" if _i == CARDS.size() - 1 else "التالي (Enter)"
	_prog.text = "%d / %d" % [_i + 1, CARDS.size()]


func _advance() -> void:
	_i += 1
	if _i >= CARDS.size():
		_finish()
	else:
		_show()


func _finish() -> void:
	var f := FileAccess.open(FLAG, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
	var par := get_parent()
	get_viewport().gui_release_focus()  # V20 QA: the Enter that closes the tour must not reach another control
	queue_free()
	if par != null and par.has_method("_refresh_tutorial"):
		par.call_deferred("_refresh_tutorial")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _story_on:
			if event.keycode == KEY_ESCAPE:
				_end_story()
			else:
				_next_line()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			_finish()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_advance()
		get_viewport().set_input_as_handled()
