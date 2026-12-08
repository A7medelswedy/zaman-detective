class_name ClockRoomIntro
extends Control
## V4.3: Archivist-led Clock Room intro (first ~minute). Click/Enter/Space advances, Skip button ends it.
## The tutorial case is the prehistoric missing fire stone (first era).
## Drawn backdrop: the broken clock chamber — a huge dim clock face, slow gears, drifting time shards.

signal finished

## V16.4: same name and stakes as content/meta/meta.yaml and docs/STORY_BIBLE.md (unvoiced lines).
const LINES: Array[String] = [
	"أمين الأرشيف: اصحى يا محقق. دي غرفة الساعة، والبوابة اللي وقّعتك هنا اتكسرت.",
	"أمين الأرشيف: في حد بيعدّي في الزمن قصد، وبيسيب في كل عصر ورقة أو علامة مزوّرة.",
	"أمين الأرشيف: كل تزويرة سابت جريمة صغيرة وراها. حلّ الجريمة، ترجع حتة من البوابة.",
	"أمين الأرشيف: أول محطة: وادي النيل قبل التاريخ. حجر النار اختفى، والبرد داخل على القبيلة.",
	"أمين الأرشيف: الناس هناك بتكدب لأسبابها. كلّمهم، افحص المكان، وامسك الكدبة بالدليل.",
	"أمين الأرشيف: وذكرياتك بتفضل معاك من عصر لعصر. يلا بينا!",
]

var index: int = 0
var label: Label
var backdrop: Control
var _t := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("0d0a1a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var canvas := _Backdrop.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(canvas)
	backdrop = canvas
	label = Label.new()
	label.position = Vector2(60, 208)
	label.custom_minimum_size = Vector2(520, 60)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", preload("res://assets/fonts/Cairo.ttf"))
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("f2e6c8"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(label)
	var next := Button.new()
	next.text = "التالي"
	next.position = Vector2(280, 300)
	next.pressed.connect(advance)
	add_child(next)
	var skip := Button.new()
	skip.text = "تخطّي"
	skip.position = Vector2(560, 10)
	skip.pressed.connect(skip_all)
	add_child(skip)
	for b: Button in [next, skip]:  # gold cards with hover/press feedback, like every other button
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, UIKit.button_box("hub", st))
	if OS.get_environment("ZAMAN_DEBUG_LINE") != "":  # dev/QA only: start on line N for screenshots
		index = int(OS.get_environment("ZAMAN_DEBUG_LINE"))
	label.text = LINES[index]  # text now; voice/pulse deferred until autoloads are ready
	call_deferred("_show")


func current_line() -> String:
	return LINES[index] if index < LINES.size() else ""


func advance() -> void:
	index += 1
	if index >= LINES.size():
		finished.emit()
	else:
		_show()


func skip_all() -> void:
	index = LINES.size()
	finished.emit()


func _show() -> void:
	Sound.play_music("hub")  # no-op when it is already playing (coming from the title)
	Sound.play_ambience("hub")
	label.text = LINES[index]
	# Play voice for this line
	Sound.play_voice(LINES[index])
	if index == 1 and backdrop != null and backdrop.has_method("pulse"):
		# "الزمن اتبعثر": the chamber shudders and time is visibly sucked into the crack
		backdrop.pulse()
		Sound.play_sfx("suction")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


## The chamber: broken clock face, slow gears, drifting shards. Pure code, no assets.
class _Backdrop:
	extends Control
	var t := 0.0
	var pulse_start := -1.0
	const PULSE_LEN := 1.6


	func pulse() -> void:
		pulse_start = t


	func _pulse_e() -> float:
		if pulse_start < 0.0:
			return 0.0
		var pp := (t - pulse_start) / PULSE_LEN
		if pp >= 1.0:
			return 0.0
		return sin(clampf(pp, 0.0, 1.0) * PI)


	func _process(delta: float) -> void:
		t += delta
		queue_redraw()


	func _gear(c: Vector2, r: float, teeth: int, rot: float, col: Color) -> void:
		for i in teeth:
			var a := rot + float(i) / teeth * TAU
			var p1 := c + Vector2(cos(a), sin(a)) * r
			var p2 := c + Vector2(cos(a + 0.18), sin(a + 0.18)) * (r * 1.22)
			var p3 := c + Vector2(cos(a - 0.18), sin(a - 0.18)) * (r * 1.22)
			draw_colored_polygon(PackedVector2Array([p1, p2, p3]), col)
		draw_circle(c, r, col)
		draw_circle(c, r * 0.72, Color("0d0a1a"))
		draw_arc(c, r * 0.85, 0, TAU, 32, col.darkened(0.3), 2.0)


	func _draw() -> void:
		var s := size
		if s.x < 10:
			s = Vector2(640, 360)
		var kx := s.x / 640.0
		var ky := s.y / 360.0
		var e := _pulse_e()
		if e > 0.0:
			draw_set_transform(Vector2(sin(t * 55.0), cos(t * 47.0)) * e * 2.5 * kx, 0.0, Vector2.ONE)
		# deep chamber falloff
		draw_rect(Rect2(Vector2.ZERO, s), Color("0d0a1a"))
		draw_rect(Rect2(0, s.y * 0.55, s.x, s.y * 0.45), Color("0a0714"))
		# the great broken clock, dimmed behind everything
		var c := Vector2(s.x * 0.5, s.y * 0.40)
		var R := 118.0 * kx
		draw_circle(c, R * 1.5, Color(0.9, 0.75, 0.35, 0.05))
		draw_circle(c, R * 1.22, Color(0.9, 0.75, 0.35, 0.06))
		draw_arc(c, R, 0, TAU, 64, Color(0.85, 0.7, 0.35, 0.55), 4.0 * kx)
		draw_arc(c, R * 0.86, 0, TAU, 64, Color(0.85, 0.7, 0.35, 0.25), 2.0 * kx)
		# a crack across the dial: the broken portal
		var crack := PackedVector2Array([c + Vector2(-0.28 * R, -R), c + Vector2(-0.05 * R, -0.35 * R), c + Vector2(-0.22 * R, 0.05 * R), c + Vector2(0.02 * R, 0.5 * R), c + Vector2(-0.08 * R, R)])
		draw_polyline(crack, Color("0d0a1a"), 7.0 * kx)
		draw_polyline(crack, Color(0.85, 0.7, 0.35, 0.35), 1.6 * kx)
		for i in 60:
			var a := float(i) / 60.0 * TAU - PI * 0.5
			var big := i % 5 == 0
			var r1 := R * (0.78 if big else 0.83)
			draw_line(c + Vector2(cos(a), sin(a)) * r1, c + Vector2(cos(a), sin(a)) * R * 0.94, Color(0.9, 0.75, 0.4, 0.8 if big else 0.35), 3.0 * kx if big else 1.4 * kx)
		# hands frozen mid-break; they shudder and spin while the pulse sucks time in
		var ha := -PI * 0.42 + sin(t * 0.7) * 0.02 - e * (t - pulse_start) * 4.0
		var ma := PI * 0.24 - sin(t * 0.7) * 0.03 - e * (t - pulse_start) * 7.0
		draw_line(c, c + Vector2(cos(ha), sin(ha)) * R * 0.5, Color("d9a93c"), 5.0 * kx)
		draw_line(c, c + Vector2(cos(ma), sin(ma)) * R * 0.74, Color("f2c660"), 3.0 * kx)
		draw_circle(c, 6.0 * kx, Color("f2c660"))
		# slow gears, corners
		_gear(Vector2(s.x * 0.10, s.y * 0.16), 26.0 * kx, 9, t * 0.25, Color("241d33"))
		_gear(Vector2(s.x * 0.20, s.y * 0.30), 16.0 * kx, 7, -t * 0.4, Color("1d1730"))
		_gear(Vector2(s.x * 0.90, s.y * 0.14), 22.0 * kx, 8, -t * 0.3, Color("241d33"))
		_gear(Vector2(s.x * 0.83, s.y * 0.27), 13.0 * kx, 6, t * 0.45, Color("1d1730"))
		# time shards spiral slowly INTO the crack (the gate leaks time); the pulse yanks them in
		for i in 9:
			var cycle := fposmod(t * (0.05 + 0.013 * i) + i * 0.17, 1.0)
			var rad := (1.0 - cycle) * s.x * 0.55
			var ang := i * 2.4 + t * (0.25 + i * 0.04) + cycle * 2.2
			if e > 0.0:
				rad *= (1.0 - e * 0.75)
				ang += e * 3.0
			var pos := c + Vector2(cos(ang), sin(ang)) * rad
			var alpha: float = 0.08 + 0.10 * sin(cycle * PI) + e * 0.45
			var shard := PackedVector2Array([pos + Vector2(0, -6 * ky), pos + Vector2(4 * kx, 0), pos + Vector2(0, 6 * ky), pos + Vector2(-4 * kx, 0)])
			draw_colored_polygon(shard, Color(0.9, 0.78, 0.4, alpha))
		# the crack flares during the pulse
		if e > 0.0:
			draw_polyline(crack, Color(0.95, 0.85, 0.55, 0.5 * e), (1.6 + 3.5 * e) * kx)
			draw_circle(c, R * 0.4 * e, Color(0.95, 0.82, 0.5, 0.22 * e))
		# light pooled on the floor
		var pts := PackedVector2Array()
		for i in 25:
			var a2 := float(i) / 24.0 * TAU
			pts.append(Vector2(s.x * 0.5, s.y * 0.66) + Vector2(cos(a2) * s.x * 0.30, sin(a2) * s.y * 0.05))
		draw_colored_polygon(pts, Color(0.9, 0.75, 0.35, 0.07))
		# reading band behind the text
		draw_rect(Rect2(40 * kx, 200 * ky, s.x - 80 * kx, 82 * ky), Color(0.02, 0.016, 0.05, 0.62))
		# vignette
		draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, 26 * ky)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(0, s.y - 20 * ky, s.x, 20 * ky), Color(0, 0, 0, 0.5))
		if e > 0.0:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
