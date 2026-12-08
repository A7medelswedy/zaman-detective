class_name PortalHub
extends Node2D
## Portal hub: the between-eras space where player chooses next era.
## Shows fragments, available eras, and plays travel effect.

signal era_selected(era_id: String)
signal finale_requested
signal travel_started(era_id: String)
signal travel_completed(era_id: String)

const ERA_ORDER := ["prehistoric", "pharaonic", "fatimid"]
const ERA_LABELS := {
	"prehistoric": "ما قبل التاريخ — وادي النيل (٧٠٠٠ ق.م)",
	"pharaonic": "مصر الفرعونية — الجيزة (٢٥٠٠ ق.م)",
	"fatimid": "القاهرة الفاطمية — الأزهر (١٠٠٠ م)"
}
# Per-era accent colour used on the card edge (era identity, not case truth).
const ERA_ACCENTS := {
	"prehistoric": Color("8a9a5b"),
	"pharaonic": Color("d9a93c"),
	"fatimid": Color("4a90a4")
}

var fragments: int = 0
var available_eras: Array[String] = []
var current_era: String = ""
var backdrop: Control
var particle_system: CPUParticles2D
var container: VBoxContainer
var fragment_label: Label
var era_buttons: Array[Button] = []
var archivist_label: RichTextLabel
var finale_button: Button
var _dbg_travel_at := 0  # dev/QA only (ZAMAN_DEBUG_TRAVEL)
var _dbg_quit_at := 0  # dev/QA only (ZAMAN_DEBUG_QUIT, seconds after travel starts)


func _ready() -> void:
	VoiceGate.ensure_limiter()
	Sound.play_music("hub")
	Sound.play_ambience("hub")
	# Build the hub UI
	_build_ui()
	_update_from_state()


func _card_style(bg: Color, edge: Color, edge_width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(1)
	sb.border_width_left = edge_width
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(6)
	return sb


func _build_ui() -> void:
	# Drawn chamber backdrop: the broken portal itself (same visual language as the Clock Room)
	backdrop = _HubBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)
	bg_layer.add_child(backdrop)

	# Particle system for portal effect
	particle_system = CPUParticles2D.new()
	particle_system.amount = 30
	particle_system.lifetime = 2.0
	particle_system.one_shot = false
	particle_system.emitting = false
	particle_system.explosiveness = 0.3
	particle_system.initial_velocity_min = 20.0
	particle_system.initial_velocity_max = 60.0
	particle_system.gravity = Vector2(0, -10)
	particle_system.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particle_system.emission_sphere_radius = 20.0
	particle_system.position = Vector2(320, 180)
	add_child(particle_system)

	# UI container
	container = VBoxContainer.new()
	var layer := CanvasLayer.new()  # Control layout needs a Control/canvas parent, not a Node2D
	add_child(layer)
	layer.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.offset_left = 110
	container.offset_right = -110
	container.offset_top = 6
	container.offset_bottom = -4
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 4)
	container.pivot_offset = Vector2(320, 180)  # vortex pulls the UI into the gate
	if OS.get_environment("ZAMAN_DEBUG_TRAVEL") != "":  # dev/QA only: auto-run the vortex for screenshots
		_dbg_travel_at = Time.get_ticks_msec() + 4000

	# Title
	var title = Label.new()
	title.text = "البوابة المكسورة"
	title.text_direction = Control.TEXT_DIRECTION_RTL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("f2e3b3"))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 2)
	container.add_child(title)

	var who := Label.new()
	who.text = "إنت شاب من ٢٠٢٦ وقعت في الزمن. اكشف الكدّاب في كل عصر ورجّع قطع البوابة التلاتة."
	who.text_direction = Control.TEXT_DIRECTION_RTL
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.add_theme_font_size_override("font_size", 11)
	who.add_theme_color_override("font_color", Color("ffd98a"))
	container.add_child(who)

	# Fragments counter
	fragment_label = Label.new()
	fragment_label.text_direction = Control.TEXT_DIRECTION_RTL
	fragment_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fragment_label.add_theme_font_size_override("font_size", 13)
	fragment_label.add_theme_color_override("font_color", Color("c9b98a"))
	container.add_child(fragment_label)

	# Era cards
	var btn_container = VBoxContainer.new()
	btn_container.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_container.add_theme_constant_override("separation", 4)
	container.add_child(btn_container)

	for era_id in ERA_ORDER:
		var accent: Color = ERA_ACCENTS[era_id]
		var btn = Button.new()
		btn.text = ERA_LABELS[era_id]
		btn.text_direction = Control.TEXT_DIRECTION_RTL
		btn.custom_minimum_size = Vector2(400, 28)
		btn.add_theme_font_size_override("font_size", 15)
		btn.disabled = true
		btn.add_theme_stylebox_override("normal", _card_style(Color("161126", 0.92), accent, 4))
		btn.add_theme_stylebox_override("hover", _card_style(Color("211a36", 0.95), accent.lightened(0.25), 5))
		btn.add_theme_stylebox_override("pressed", _card_style(Color("0e0b1a", 0.95), accent, 4))
		btn.add_theme_stylebox_override("disabled", _card_style(Color("100d18", 0.85), Color("3a3448"), 3))
		btn.add_theme_color_override("font_color", Color("f0e6cf"))
		btn.add_theme_color_override("font_hover_color", Color("fff6dd"))
		btn.add_theme_color_override("font_disabled_color", Color("6b6478"))
		btn.pressed.connect(_on_era_pressed.bind(era_id))
		btn_container.add_child(btn)
		era_buttons.append(btn)

	# V3.6: the Archivist speaks here between eras; the finale door opens when all traces are found
	var arch_panel := PanelContainer.new()
	var arch_sb := StyleBoxFlat.new()
	arch_sb.bg_color = Color(0.02, 0.016, 0.05, 0.62)
	arch_sb.set_corner_radius_all(8)
	arch_sb.set_content_margin_all(4)
	arch_panel.add_theme_stylebox_override("panel", arch_sb)
	container.add_child(arch_panel)
	archivist_label = RichTextLabel.new()
	archivist_label.text_direction = Control.TEXT_DIRECTION_RTL
	archivist_label.fit_content = false
	archivist_label.scroll_active = true
	archivist_label.bbcode_enabled = false
	archivist_label.custom_minimum_size = Vector2(400, 96)   # fits the longest hub_lines set; scroll_active is the safety net
	archivist_label.add_theme_font_size_override("normal_font_size", 11)
	archivist_label.add_theme_color_override("default_color", Color("e8dfc8"))
	arch_panel.add_child(archivist_label)
	finale_button = Button.new()
	finale_button.text = "الغرفة الأخيرة: واجه المزوّر"
	finale_button.text_direction = Control.TEXT_DIRECTION_RTL
	finale_button.custom_minimum_size = Vector2(400, 36)
	finale_button.add_theme_font_size_override("font_size", 15)
	finale_button.add_theme_stylebox_override("normal", _card_style(Color("2a1a10", 0.95), Color("d9a93c"), 4))
	finale_button.add_theme_stylebox_override("hover", _card_style(Color("3a2414", 0.95), Color("f2c660"), 5))
	finale_button.add_theme_color_override("font_color", Color("ffe9b0"))
	finale_button.visible = false
	finale_button.pressed.connect(func() -> void: finale_requested.emit())
	container.add_child(finale_button)



func _update_from_state() -> void:
	fragments = GameState.fragments.size()
	fragment_label.text = "قطع البوابة: %d / 3  |  آثار المزوّر: %d / 3" % [fragments, GameState.traces.size()]
	var new_text := archivist_text(fragments)
	if new_text != archivist_label.text:
		archivist_label.text = new_text
		# Play voice for the new text, one line after the other (V12.7: a loop of play_voice kept only the last)
		Sound.play_voices(Array(new_text.split("\n")))
	finale_button.visible = GameState.finale_ready()
	# The finale door must fit on the 360 px screen: the Archivist's scroll box gives up the room.
	archivist_label.custom_minimum_size = Vector2(400, 44 if finale_button.visible else 96)

	# Determine available eras based on progress
	available_eras.clear()
	if fragments == 0:
		available_eras = ["prehistoric"]
	elif fragments == 1:
		available_eras = ["pharaonic"]
	elif fragments == 2:
		available_eras = ["fatimid"]
	else:
		available_eras = ["prehistoric", "pharaonic", "fatimid"]  # All unlocked for replay

	for i in ERA_ORDER.size():
		var era_id = ERA_ORDER[i]
		var btn = era_buttons[i]
		btn.disabled = era_id not in available_eras or not ResourceLoader.exists("res://scenes/eras/%s.tscn" % era_id)
		if era_id == GameState.current_era:
			btn.text = ERA_LABELS[era_id]
		else:
			btn.text = ERA_LABELS[era_id]
		if btn.disabled:  # V20 QA: a solved era is not "locked"; the Cairo font has no arrow glyph
			btn.text += "  (اتحلّت)" if era_id in GameState.fragments else "  (مقفول)"
		elif available_eras.size() == 1:
			btn.text += "  — ابدأ هنا" if fragments == 0 else "  — كمّل هنا"


## Archivist/Forger lines for the hub at this progress (testable without UI).
static func archivist_text(fragments: int) -> String:
	var parts: PackedStringArray = []
	for l: Dictionary in GameState.meta.hub_lines(fragments):
		var who := "أمين الأرشيف" if l.get("speaker", "") == "archivist" else "المزوّر"
		parts.append("%s: %s" % [who, l.get("text_ar", "")])
	return "\n".join(parts)


func _on_era_pressed(era_id: String) -> void:
	if era_id not in available_eras:
		return
	travel_started.emit(era_id)
	_start_travel_effect(era_id)


func _start_travel_effect(era_id: String) -> void:
	# The broken gate sucks the player through time: backdrop vortex + UI pulled into the crack
	if backdrop != null and backdrop.has_method("suck"):
		backdrop.suck()
	Sound.play_sfx("portal")
	Sound.play_sfx("suction")
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(container, "scale", Vector2(0.05, 0.05), 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(container, "rotation", 0.6, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(container, "modulate:a", 0.0, 1.4).set_delay(0.2)

	# Activate particles
	particle_system.emitting = true
	particle_system.scale = Vector2(1, 1)
	var tween2 = create_tween()
	tween2.tween_property(particle_system, "scale", Vector2(3, 3), 1.0)
	tween2.tween_property(particle_system, "modulate:a", 0, 1.0).set_delay(1.0)

	# Complete travel after effect
	var timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 2.2
	timer.timeout.connect(_on_travel_complete.bind(era_id))
	add_child(timer)
	timer.start()


func _on_travel_complete(era_id: String) -> void:
	travel_completed.emit(era_id)
	era_selected.emit(era_id)
	queue_free()


func _process(_delta: float) -> void:
	if _dbg_travel_at > 0 and Time.get_ticks_msec() >= _dbg_travel_at:  # dev/QA only (ZAMAN_DEBUG_TRAVEL)
		_dbg_travel_at = 0
		_start_travel_effect(OS.get_environment("ZAMAN_DEBUG_TRAVEL"))
		if OS.get_environment("ZAMAN_DEBUG_QUIT") != "":
			_dbg_quit_at = Time.get_ticks_msec() + int(OS.get_environment("ZAMAN_DEBUG_QUIT")) * 1000
	if _dbg_quit_at > 0 and Time.get_ticks_msec() >= _dbg_quit_at:
		get_tree().quit()


## The chamber: broken clock face, slow gears, drifting shards. Pure code, no assets.
## Idle: time shards spiral slowly INTO the cracked dial (the gate is always leaking time).
## suck(): travel vortex — everything converges on the crack, rings spin up, flash out.
class _HubBackdrop:
	extends Control
	var t := 0.0
	var suck_start := -1.0
	const SUCK_LEN := 1.7


	func suck() -> void:
		suck_start = t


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
		# deep chamber falloff
		draw_rect(Rect2(Vector2.ZERO, s), Color("0d0a1a"))
		draw_rect(Rect2(0, s.y * 0.55, s.x, s.y * 0.45), Color("0a0714"))
		# the great broken clock, dimmed behind everything
		var c := Vector2(s.x * 0.5, s.y * 0.42)
		var R := 150.0 * kx
		var p := 0.0
		if suck_start >= 0.0:
			p = clampf((t - suck_start) / SUCK_LEN, 0.0, 1.0)
		var spin := (t - suck_start) * 3.0 * p if suck_start >= 0.0 else 0.0
		draw_circle(c, R * 1.5, Color(0.9, 0.75, 0.35, 0.04))
		draw_circle(c, R * 1.22, Color(0.9, 0.75, 0.35, 0.05))
		draw_arc(c, R, 0, TAU, 64, Color(0.85, 0.7, 0.35, 0.40), 4.0 * kx)
		draw_arc(c, R * 0.86, 0, TAU, 64, Color(0.85, 0.7, 0.35, 0.18), 2.0 * kx)
		# a crack across the dial: the broken portal
		var crack := PackedVector2Array([c + Vector2(-0.28 * R, -R), c + Vector2(-0.05 * R, -0.35 * R), c + Vector2(-0.22 * R, 0.05 * R), c + Vector2(0.02 * R, 0.5 * R), c + Vector2(-0.08 * R, R)])
		draw_polyline(crack, Color("0d0a1a"), 7.0 * kx)
		draw_polyline(crack, Color(0.85, 0.7, 0.35, 0.28), 1.6 * kx)
		for i in 60:
			var a := float(i) / 60.0 * TAU - PI * 0.5
			var big := i % 5 == 0
			var r1 := R * (0.78 if big else 0.83)
			draw_line(c + Vector2(cos(a), sin(a)) * r1, c + Vector2(cos(a), sin(a)) * R * 0.94, Color(0.9, 0.75, 0.4, 0.55 if big else 0.25), 3.0 * kx if big else 1.4 * kx)
		# hands frozen mid-break; spun wildly backward while the gate sucks time in
		var ha := -PI * 0.42 + sin(t * 0.7) * 0.02 - spin
		var ma := PI * 0.24 - sin(t * 0.7) * 0.03 - spin * 2.0
		draw_line(c, c + Vector2(cos(ha), sin(ha)) * R * 0.5, Color("d9a93c").darkened(0.15), 5.0 * kx)
		draw_line(c, c + Vector2(cos(ma), sin(ma)) * R * 0.74, Color("f2c660").darkened(0.1), 3.0 * kx)
		draw_circle(c, 6.0 * kx, Color("f2c660"))
		# slow gears, corners (race during the vortex)
		var gs := 1.0 + 9.0 * p
		_gear(Vector2(s.x * 0.08, s.y * 0.14), 26.0 * kx, 9, t * 0.25 * gs, Color("241d33"))
		_gear(Vector2(s.x * 0.17, s.y * 0.28), 16.0 * kx, 7, -t * 0.4 * gs, Color("1d1730"))
		_gear(Vector2(s.x * 0.92, s.y * 0.13), 22.0 * kx, 8, -t * 0.3 * gs, Color("241d33"))
		_gear(Vector2(s.x * 0.85, s.y * 0.26), 13.0 * kx, 6, t * 0.45 * gs, Color("1d1730"))
		# time shards: idle = slow spiral into the crack; vortex = hard pull
		for i in 9:
			var pos: Vector2
			var alpha: float
			if suck_start < 0.0:
				var cycle := fposmod(t * (0.045 + 0.012 * i) + i * 0.17, 1.0)
				var rad := (1.0 - cycle) * s.x * 0.52
				var ang := i * 2.4 + t * (0.25 + i * 0.04) + cycle * 2.2
				pos = c + Vector2(cos(ang), sin(ang)) * rad
				alpha = (0.06 + 0.10 * sin(cycle * PI)) * (1.0 - cycle * 0.4)
			else:
				var ease := 1.0 - pow(1.0 - p, 2.2)
				var rad2 := (1.0 - ease) * s.x * (0.30 + 0.05 * i)
				var ang2 := i * 2.4 + suck_start * 0.3 + p * (6.0 + i)
				pos = c + Vector2(cos(ang2), sin(ang2)) * rad2
				alpha = 0.15 + 0.65 * p
			var shard := PackedVector2Array([pos + Vector2(0, -6 * ky), pos + Vector2(4 * kx, 0), pos + Vector2(0, 6 * ky), pos + Vector2(-4 * kx, 0)])
			draw_colored_polygon(shard, Color(0.9, 0.78, 0.4, alpha))
		# vortex rings + crack glow + flash when sucking
		if suck_start >= 0.0:
			for k in 5:
				var rr := R * (0.45 + 0.22 * k) * (1.0 - 0.55 * p)
				var a0 := t * (2.5 + 7.0 * p) + k * 1.3
				draw_arc(c, rr, a0, a0 + PI * (0.7 + 0.9 * p), 28, Color(0.92, 0.76, 0.4, 0.10 + 0.35 * p), (1.5 + 2.0 * p) * kx)
			draw_circle(c, R * 0.35 * p, Color(0.95, 0.82, 0.5, 0.30 * p))
			draw_polyline(crack, Color(0.95, 0.85, 0.55, 0.3 + 0.6 * p), (1.6 + 3.0 * p) * kx)
			if p > 0.85:
				draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.93, 0.72, (p - 0.85) / 0.15 * 0.95))
		# vignette
		draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, 26 * ky)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(0, s.y - 20 * ky, s.x, 20 * ky), Color(0, 0, 0, 0.5))
