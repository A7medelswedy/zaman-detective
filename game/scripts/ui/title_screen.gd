class_name TitleScreen
extends Control
## V4.3 title screen: new game / continue (if a save exists) / controls overlay / settings.

signal new_game
signal continue_game
signal settings_requested
signal archive_requested

const CONTROLS: Array[String] = [
	"الحركة: الأسهم أو WASD",
	"كلّم / افحص: E",
	"الدفتر: N",
	"تلميح (بيكلّف وقت): H",
	"تخطّي خطوة الشرح: T",
]

## Credits screen: CC BY requires visible attribution. Full list: docs/CREDITS.md.
const CREDITS: Array[String] = [
	"\"Egyptian Column with painting\" by Samuel Francis Johnson (Oneironauticus)",
	"sketchfab.com/3d-models/egyptian-column-with-painting-e34879182fab4d43bfbbc5bc022bea89 - CC BY 4.0",
	"CC0: 3DAssets.dev, Quaternius, Poly Haven, ambientCG, MakeHuman, Kenney",
	"Fonts: Cairo, Reem Kufi (SIL OFL) - Engine: Godot (MIT)",
	"AI: Google Gemini, FLUX, Leonardo Phoenix, Pollinations, Qwen2.5, Claude, Instinct",
	"Voices: Gemini TTS, edge-tts (Microsoft neural voices)",
]

var credits_overlay: PanelContainer
var overlay: PanelContainer
var continue_btn: Button
var portal: PortalSwirl


static func has_save() -> bool:
	return FileAccess.file_exists(GameState.SAVE_PATH)


func _ready() -> void:
	Sound.play_music("hub")
	Sound.play_ambience("hub")


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.build_theme("hub")  # obsidian+gold chrome (title is era-neutral)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art_path := "res://assets/art/generated/fatimid/title_key_art.png"
	if ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.texture = load(art_path)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.02, 0.06, 0.45)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
	portal = PortalSwirl.new()
	portal.position = Vector2(120, 10)
	portal.size = Vector2(400, 340)
	portal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portal)
	var box := VBoxContainer.new()
	box.position = Vector2(200, 14)
	box.custom_minimum_size = Vector2(240, 280)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = "محقق الزمن"
	title.text_direction = Control.TEXT_DIRECTION_RTL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)
	var tag := Label.new()
	tag.text = "إنت شاب من ٢٠٢٦ تايه في الزمن.\nاكشف الكدّاب في كل عصر.
دوّر على الحقيقة يا محقق."
	tag.text_direction = Control.TEXT_DIRECTION_RTL
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 4)
	tag.add_theme_constant_override("line_spacing", -3)  # three lines + five buttons fit 360 px
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size = Vector2(240, 0)
	box.add_child(tag)
	_btn(box, "لعبة جديدة", func() -> void: new_game.emit())
	continue_btn = _btn(box, "كمّل", func() -> void: continue_game.emit())
	continue_btn.disabled = not has_save()
	# V13.1: a first-time player has nothing to continue; hide the off-style disabled box
	continue_btn.visible = not continue_btn.disabled
	_btn(box, "الأرشيف", func() -> void: archive_requested.emit())
	_btn(box, "التحكم", show_controls)
	_btn(box, "الإعدادات", func() -> void: settings_requested.emit())
	overlay = PanelContainer.new()
	overlay.visible = false
	overlay.position = Vector2(150, 70)
	overlay.custom_minimum_size = Vector2(340, 200)
	var ov := VBoxContainer.new()
	overlay.add_child(ov)
	for line in CONTROLS:
		var l := Label.new()
		l.text = line
		l.text_direction = Control.TEXT_DIRECTION_RTL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ov.add_child(l)
	var close := Button.new()
	close.text = "تمام"
	close.pressed.connect(func() -> void: overlay.visible = false)
	ov.add_child(close)
	add_child(overlay)
	_build_credits()
	if OS.get_environment("ZAMAN_DEBUG_OPEN") == "archive":  # dev/QA only: auto-open the archive for screenshot audits
		for era_id: String in ["prehistoric", "pharaonic", "fatimid"]:
			GameState.codex.unlock_era(era_id)
		var qa_timer := Timer.new()  # delay so main.gd has connected the signal
		qa_timer.wait_time = 1.0
		qa_timer.one_shot = true
		qa_timer.autostart = true  # starts on tree entry (start() in _init fails: not in tree yet)
		add_child(qa_timer)
		qa_timer.timeout.connect(func() -> void: archive_requested.emit())


func _build_credits() -> void:
	var open_btn := _btn(self, "المصادر", func() -> void: credits_overlay.visible = true)
	open_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)
	open_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	credits_overlay = PanelContainer.new()
	credits_overlay.visible = false
	var solid := StyleBoxFlat.new()  # opaque: the title buttons must not bleed through the text
	solid.bg_color = Color(0.07, 0.06, 0.1)
	solid.set_content_margin_all(16)
	credits_overlay.add_theme_stylebox_override("panel", solid)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	credits_overlay.add_child(list)
	for line in CREDITS:
		var l := Label.new()
		l.text = line
		l.text_direction = Control.TEXT_DIRECTION_LTR
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		l.add_theme_font_size_override("font_size", 11)
		list.add_child(l)
	_btn(list, "تمام", func() -> void: credits_overlay.visible = false)
	add_child(credits_overlay)
	credits_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	credits_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	credits_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	if OS.get_environment("ZAMAN_DEBUG_OPEN") == "credits":  # dev/QA only, for screenshots
		credits_overlay.visible = true


func show_controls() -> void:
	overlay.visible = true


func _btn(parent: Node, label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
