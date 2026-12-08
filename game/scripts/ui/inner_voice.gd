class_name InnerVoice
extends Control
## Inner voice: witty Egyptian Arabic comments comparing eras.
## Shows on era arrival, anachronism, lie broken, fact unlocked, case solved.

## Banner rules (V14.3): one at a time (a new line replaces the old one), times out by itself,
## dismissed by any panel opening or a scene change. Sits at the top, between the quest
## scroll and the minimap, so it never covers the characters (V14.6).

const GROUP := "inner_voice"
const MS_PER_CHAR := 55
const MIN_MS := 4000
const MAX_MS := 9000
## V13.1: y 58 -> 49 (flush under the compass strip) so the card no longer hides the NPC
## name plates; it still stays clear of the characters.
const EXPLORE_RECT := Rect2(192, 49, 314, 0)
const TOP_Y := 52.0  # used while a dialogue is open (V14.4)

@export var fade_duration_ms: int = 500

var duration_ms: int = MIN_MS
var _label: RichTextLabel
var _bg: PanelContainer


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = PanelContainer.new()
	_bg.add_theme_stylebox_override("panel", _make_stylebox())
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.offset_left = EXPLORE_RECT.position.x
	_bg.offset_right = EXPLORE_RECT.end.x
	_bg.offset_top = EXPLORE_RECT.position.y
	_bg.offset_bottom = EXPLORE_RECT.position.y
	add_child(_bg)
	_label = RichTextLabel.new()
	_label.text_direction = Control.TEXT_DIRECTION_RTL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.custom_minimum_size = Vector2(290, 0)
	_label.add_theme_font_size_override("normal_font_size", 12)
	_label.add_theme_font_size_override("italics_font_size", 10)
	_label.add_theme_color_override("default_color", Color(1, 1, 1))
	_bg.add_child(_label)
	visible = false
	modulate = Color(1, 1, 1, 0)


func _make_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.05, 0.2, 0.85)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.border_color = Color(0.6, 0.3, 0.9, 0.8)
	return sb


## Reading time grows with the line, within sane limits.
static func duration_for(line: String) -> int:
	return clampi(line.length() * MS_PER_CHAR, MIN_MS, MAX_MS)


func display(line: String, era_from: int = -1, era_to: int = -1) -> void:
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self:
			(other as InnerVoice).dismiss()
	duration_ms = duration_for(line)
	visible = true
	modulate = Color(1, 1, 1, 0)

	# Format the line with era markers if provided
	var formatted: String = line
	if era_from > 0 and era_to > 0:
		var era_names := {1: "ما قبل التاريخ", 2: "مصر الفرعونية", 3: "القاهرة الفاطمية"}
		var from_name: String = era_names.get(era_from, "العصر %d" % era_from)
		var to_name: String = era_names.get(era_to, "العصر %d" % era_to)
		formatted = "[i][color=#aaa]من %s إلى %s[/color][/i]\n%s" % [from_name, to_name, line]

	_label.text = formatted
	if line.length() > 110 and _bg.offset_left == EXPLORE_RECT.position.x:
		# V20 QA: a long echo line in the narrow card grew down over the NPCs; a wide card keeps it short
		_bg.offset_left = 70
		_bg.offset_right = 570
		_label.custom_minimum_size = Vector2(476, 0)
	_label.visible_ratio = 0
	Sound.play_voice(line)
	# V12.7: a voiced line keeps its subtitle until the speech ends (+0.6 s), and the typewriter finishes
	# no later than the voice does
	duration_ms = maxi(duration_ms, int(Sound.voice_length(line) * 1000.0) + 600)
	if not Sound.wants_subtitle(line):
		_bg.visible = false  # voiced and subtitles off: no empty box on screen

	# Fade in + typewriter, hold, then leave by itself
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, fade_duration_ms / 1000.0)
	tween.tween_property(_label, "visible_ratio", 1.0, duration_ms * 0.4 / 1000.0)
	tween.tween_interval(duration_ms * 0.6 / 1000.0)
	tween.tween_property(self, "modulate:a", 0.0, fade_duration_ms / 1000.0)
	tween.tween_callback(dismiss)


func dismiss() -> void:
	remove_from_group(GROUP)
	var parent := get_parent()
	if parent is CanvasLayer and parent.has_meta(GROUP):
		parent.queue_free()
	else:
		queue_free()


static func dismiss_all(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(GROUP):
		(n as InnerVoice).dismiss()


## Static helper to show inner voice from anywhere
static func say(line: String, era_from: int = -1, era_to: int = -1, parent: Node = null) -> void:
	var host: Node = parent if parent else (Engine.get_main_loop() as SceneTree).root
	var layer := CanvasLayer.new()  # its own canvas: the scene is a Node2D under the 3D realm
	layer.layer = 45
	layer.set_meta(GROUP, true)
	host.add_child(layer)
	var inner := InnerVoice.new()
	layer.add_child(inner)
	var dlg: Variant = host.get("dialogue")
	if dlg is Control and (dlg as Control).visible:
		inner.move_to_top()  # the bottom of the screen belongs to the conversation
	inner.display(line, era_from, era_to)


func move_to_top() -> void:
	_bg.offset_left = 110  # wider while a dialogue is open
	_bg.offset_right = 530
	_label.custom_minimum_size = Vector2(396, 0)
	_bg.offset_top = TOP_Y
	_bg.offset_bottom = TOP_Y
	_bg.grow_vertical = Control.GROW_DIRECTION_END


## Triggered when player shows phone/anachronism
static func on_anachronism(era_id: String, parent: Node = null) -> void:
	var lines := {
		"prehistoric": [
			"حجر بيسمع وبيرد؟ في ٢٠٢٦ ده موبايل، هنا ده سحر أسود... أو معجزة.",
			"القبيلة بتفكر إن الموبايل روح. وأنا بس بفتكر إن بطاريتي بتخلص."
		],
		"pharaonic": [
			"الكتبة بيسألوني إن كان ده 'لوح من نار'... لو بس يعرفوا إن جواه الدنيا كلها.",
			"رع رب الشمس، لو شاف شاشة مضيئة كان هيحسبها عين حورس التانية."
		],
		"fatimid": [
			"التجار عايزين يشتروا 'الآلة العجيبة' دي. في ٢٠٢٦ كنّا بنرميها لما الموديل الجديد يطلع.",
			"عالم في الأزهر بيسأل إن كان ده إصطرلاب الفرنجة. لأ يا عم، ده بس موبايل."
		]
	}
	var era_lines: Array = lines.get(era_id, ["الزمن بيختلط... الحاجات الحديثة بتظهر في أماكن مش بتاعتها."])
	var idx: int = randi() % era_lines.size()
	var line: String = era_lines[idx]
	say(line, -1, -1, parent)


## Triggered when a lie is successfully confronted
static func on_lie_broken(npc_name: String, era_id: String, parent: Node = null) -> void:
	var lines := {
		"prehistoric": [
			"كدبة %s اتكشفت. الكدب في القبيلة مابيبقاش له رجلين.",
			"الحقيقة طلعت زي النار: بتحرق الكداب وتدفي الصادق."
		],
		"pharaonic": [
			"كدبة %s وقعت. ماعت ربة العدل ما تسيبش حد.",
			"الهرم اتبنى بالحقيقة مش بالكدب. ودرس النهاردة لـ%s."
		],
		"fatimid": [
			"كدبة %s اتكشفت. في القاهرة السمعة أغلى من أي صفقة.",
			"في سوق القاهرة، الكلمة الصادقة أثمن من الدهب. و%s فهم الدرس متأخر."
		]
	}
	var era_lines: Array = lines.get(era_id, ["%s اتكشف. الكدب قدمه قصيرة."] )
	var idx: int = randi() % era_lines.size()
	var line: String = str(era_lines[idx]).replace("%s", npc_name)  # some lines name nobody
	say(line, -1, -1, parent)


## Triggered when case is solved
static func on_case_solved(era_id: String, parent: Node = null) -> void:
	var lines := {
		"prehistoric": [
			"حجر النار رجع لمكانه. القبيلة هتدفى الليلة. قطعة من البوابة اتجمعت.",
			"أول لغز اتحل. النار فضلت تولع، والبوابة بدأت ترجع لطبيعتها شوية شوية."
		],
		"pharaonic": [
			"البردية رجعت للكاتب. المفتش هيبص ويبتسم. التانية من ثلاث قطع.",
			 "أهرامات بتتنصب بالحجر والحقيقة. قطعة تانية من البوابة في إيدي."
		],
		"fatimid": [
			"الصك المزوّر اتكشف، وبيت أم حمدان فضل لأهله. قطعة تالتة... البوابة بتكمل.",
			"القضية خلصت في سوق الأزهر. ثلاث قطع، البوابة قربت تكمل."
		]
	}
	var era_lines: Array = lines.get(era_id, ["القضية اتحلت. قطعة من البوابة اتجمعت."] )
	var idx: int = randi() % era_lines.size()
	var line: String = era_lines[idx]
	say(line, -1, -1, parent)


## V3.6: act-level line from the meta-plot ("arrival", "trace", "solved").
static func on_meta(era_id: String, moment: String, parent: Node = null) -> void:
	var line: String = GameState.meta.inner_voice(era_id, moment)
	if line != "":
		say(line, -1, -1, parent)


## Triggered when an echo is discovered
static func on_echo_discovered(echo_text: String, parent: Node = null) -> void:
	var lines := [
			"اللحظة دي حصلت من قبل... في زمن تاني، حد تاني، بس نفس الصدى.",
			"الاختيارات بتاعتي في الماضي بتلاقي طريقها للحاضر. غريب أوي.",
			"التاريخ مش بس بيتكتب، هو كمان بيسمع اللي انت بتعمله."
		]
	var line: String = lines[randi() % lines.size()] + "\n\n" + echo_text
	say(line, -1, -1, parent)