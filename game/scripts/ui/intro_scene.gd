class_name IntroScene
extends Control
## Drawn night-archive hook for the intro (V19 story): a clay tablet under glass, a hooded faceless
## figure that does not steal it but WRITES a new line on it, then the portal tears open.
## Pure code drawing (no external assets). Fiction only: the archive and the figure are invented.

var t := 0.0
var phase := 0   # 0 hall + tablet, 1 figure enters, 2 figure writes, 3 figure leaves, 4 portal tears

const GOLD := Color("d9a93c")
const GOLD_HI := Color("f2c660")
const LAPIS := Color("2c5fa8")
const SIL := Color("05060a")
const TABLET := Color("9a7550")
const INK := Color("9fd0ff")


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 10:
		s = Vector2(1280, 720)
	var kx := s.x / 1280.0
	var ky := s.y / 720.0
	# night wall: soft vertical falloff
	draw_rect(Rect2(Vector2.ZERO, s), Color("0d1424"))
	draw_rect(Rect2(0, 0, s.x, s.y * 0.4), Color("0a0f1c"))
	# stars in the window sky band
	for i in 26:
		var sx := fposmod(float(i * 197), 1150.0) * kx + 40.0 * kx
		var sy := fposmod(float(i * 89), 200.0) * ky + 24.0 * ky
		draw_circle(Vector2(sx, sy), 1.4, Color(0.9, 0.93, 1.0, 0.35 + 0.2 * fposmod(float(i), 3.0) / 3.0))
	# moon, high right, with halo
	var moon := Vector2(s.x * 0.82, s.y * 0.16)
	draw_circle(moon, 64 * kx, Color(0.85, 0.88, 0.95, 0.08))
	draw_circle(moon, 46 * kx, Color(0.85, 0.88, 0.95, 0.12))
	draw_circle(moon, 30 * kx, Color("dfe6ee"))
	draw_circle(moon + Vector2(-9, -6) * kx, 24 * kx, Color("cdd6e2"))
	# tall arched windows with moonlit sky inside
	for i in 4:
		var x := s.x * (0.10 + 0.24 * i)
		var w := 92.0 * kx
		var top := 44.0 * ky
		var h := 210.0 * ky
		draw_rect(Rect2(x - 6 * kx, top - 8 * ky, w + 12 * kx, h + 8 * ky), Color("27324a"))
		draw_rect(Rect2(x, top, w, h), Color("16223c"))
		draw_circle(Vector2(x + w * 0.5, top), w * 0.5, Color("16223c"))
		draw_arc(Vector2(x + w * 0.5, top), w * 0.5 + 6 * kx, PI, TAU, 24, Color("27324a"), 10.0 * kx)
		# mullion bars
		draw_rect(Rect2(x + w * 0.5 - 2 * kx, top - w * 0.4, 4 * kx, h + w * 0.4), Color("0d1424"))
		draw_rect(Rect2(x, top + h * 0.35, w, 4 * ky), Color("0d1424"))
	# moonlight shafts, brighter near the floor
	for i in 4:
		var x := s.x * (0.12 + 0.24 * i)
		var shaft := PackedVector2Array([Vector2(x, 0), Vector2(x + 70 * kx, 0), Vector2(x + 260 * kx, s.y), Vector2(x + 120 * kx, s.y)])
		draw_colored_polygon(shaft, Color(0.62, 0.72, 0.92, 0.10))
	# fluted column silhouettes between the windows
	for i in 5:
		var cx := s.x * (0.02 + 0.24 * i)
		var cw := 34.0 * kx
		draw_rect(Rect2(cx - cw * 0.5, 0, cw, s.y * 0.74), Color("080c16"))
		draw_rect(Rect2(cx - cw * 0.8, s.y * 0.02, cw * 1.6, 18 * ky), Color("080c16"))   # capital
		draw_rect(Rect2(cx - cw * 0.7, s.y * 0.70, cw * 1.4, 16 * ky), Color("080c16"))   # base
		for f in 3:
			draw_line(Vector2(cx - cw * 0.25 + f * cw * 0.25, 30 * ky), Vector2(cx - cw * 0.25 + f * cw * 0.25, s.y * 0.70), Color(0.3, 0.38, 0.55, 0.25), 1.6)
	# marble floor with a cool sheen and perspective seams
	var fy := s.y * 0.72
	draw_rect(Rect2(0, fy, s.x, s.y - fy), Color("1a2233"))
	draw_rect(Rect2(0, fy, s.x, 6 * ky), Color("2c3852"))
	for i in 9:
		draw_line(Vector2(s.x * i / 8.0, fy), Vector2(s.x * (i - 4.0) * 1.6 + s.x * 0.5, s.y), Color(1, 1, 1, 0.05), 2.0)
	for i in 3:
		draw_line(Vector2(0, fy + (i + 1) * (s.y - fy) * 0.25), Vector2(s.x, fy + (i + 1) * (s.y - fy) * 0.25), Color(1, 1, 1, 0.04), 1.6)
	# plinth: stepped stone with a hieroglyph-style band
	var px := s.x * 0.5
	var py := fy
	draw_rect(Rect2(px - 78 * kx, py - 12 * ky, 156 * kx, 12 * ky), Color("232833"))
	draw_rect(Rect2(px - 66 * kx, py - 122 * ky, 132 * kx, 110 * ky), Color("333945"))
	draw_rect(Rect2(px - 66 * kx, py - 122 * ky, 8 * kx, 110 * ky), Color("414a59"))
	for i in 7:
		var gx := px - 48 * kx + i * 16 * kx
		draw_rect(Rect2(gx, py - 62 * ky, 9 * kx, 5 * ky), Color(0.65, 0.7, 0.8, 0.35))
		draw_rect(Rect2(gx + 3 * kx, py - 52 * ky, 4 * kx, 8 * ky), Color(0.65, 0.7, 0.8, 0.25))
	draw_rect(Rect2(px - 84 * kx, py - 136 * ky, 168 * kx, 16 * ky), Color("454e5d"))
	# V19 opening: nothing is stolen. A clay tablet sits under glass; the hooded figure WRITES on it.
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	_ellipse(Rect2(px - 120 * kx, py - 8 * ky, 240 * kx, 26 * ky), Color(1.0, 0.8, 0.3, 0.06 + 0.03 * pulse))
	var my := py - 190 * ky
	draw_circle(Vector2(px, my), (54 + 6 * pulse) * kx, Color(1.0, 0.8, 0.3, 0.08))
	var tab := Rect2(px - 36 * kx, my - 48 * ky, 72 * kx, 96 * ky)
	draw_rect(tab.grow(3 * kx), Color("4a3524"))
	draw_rect(tab, TABLET)
	draw_rect(Rect2(tab.position, Vector2(tab.size.x, 6 * ky)), TABLET.lightened(0.15))
	for row in 7:   # old incised lines of signs
		var ly := tab.position.y + 14 * ky + row * 11 * ky
		var lx := tab.position.x + 8 * kx
		while lx < tab.end.x - 10 * kx:
			var w := (4 + int(fposmod(lx * 7.0 + row * 13.0, 6.0))) * kx
			draw_rect(Rect2(lx, ly, w, 3 * ky), TABLET.darkened(0.35))
			lx += w + 3 * kx
	if phase >= 2:   # the new line, still wet: it writes itself in, then keeps glistening
		var k := clampf(t_phase() / 2.5, 0.0, 1.0) if phase == 2 else 1.0
		var iy := tab.position.y + 14 * ky + 3 * 11 * ky
		draw_rect(Rect2(tab.position.x + 8 * kx, iy - 1 * ky, (tab.size.x - 16 * kx) * k, 5 * ky), TABLET.darkened(0.2))
		draw_rect(Rect2(tab.position.x + 8 * kx, iy, (tab.size.x - 16 * kx) * k, 3 * ky), Color(INK.r, INK.g, INK.b, 0.6 + 0.4 * pulse))
	# glass vitrine over it
	draw_rect(Rect2(px - 46 * kx, py - 250 * ky, 92 * kx, 116 * ky), Color(0.75, 0.85, 1.0, 0.06))
	draw_line(Vector2(px - 46 * kx, py - 250 * ky), Vector2(px - 46 * kx, py - 134 * ky), Color(0.8, 0.9, 1.0, 0.35), 2.0)
	draw_line(Vector2(px - 40 * kx, py - 244 * ky), Vector2(px - 20 * kx, py - 150 * ky), Color(0.85, 0.92, 1.0, 0.14), 5.0)
	# the figure: hood, no face, cloak
	if phase >= 1 and phase <= 3:
		var tx := s.x * 0.12 + (s.x * 0.28) * clampf(t_phase() / 3.0, 0.0, 1.0)
		if phase >= 3:
			tx = s.x * 0.40 - s.x * 0.5 * clampf(t_phase() / 3.0, 0.0, 1.0)
		elif phase == 2:
			tx = s.x * 0.40
		var base := Vector2(tx, py + 70 * ky)
		var sway := sin(t * 6.0) * 4.0 * kx if phase != 2 else 0.0
		var cloak := PackedVector2Array([base + Vector2(-52 * kx, 0), base + Vector2(-38 * kx + sway, -150 * ky), base + Vector2(-18 * kx, -215 * ky), base + Vector2(0, -236 * ky), base + Vector2(18 * kx, -215 * ky), base + Vector2(38 * kx - sway, -150 * ky), base + Vector2(52 * kx, 0)])
		draw_colored_polygon(cloak, SIL)
		draw_circle(base + Vector2(0, -206 * ky), 25 * kx, SIL)
		draw_arc(base + Vector2(0, -206 * ky), 25 * kx, PI * 1.15, PI * 1.85, 12, Color(0.6, 0.7, 0.9, 0.5), 2.5)   # moonlit hood rim
		_ellipse(Rect2(base.x - 60 * kx, base.y - 4 * ky, 120 * kx, 16 * ky), Color(0, 0, 0, 0.4))
		if phase == 2:   # an arm reaching to the tablet with a stylus, moving along the new line
			var k2 := clampf(t_phase() / 2.5, 0.0, 1.0)
			var tip := Vector2(tab.position.x + 8 * kx + (tab.size.x - 16 * kx) * k2, tab.position.y + 47 * ky)
			draw_line(base + Vector2(30 * kx, -150 * ky), tip + Vector2(-6 * kx, 6 * ky), SIL, 14.0 * kx)
			draw_line(tip + Vector2(-8 * kx, 8 * ky), tip, Color("c8b48a"), 2.5 * kx)
	# the portal tears open where the figure left: a jagged crack of light
	if phase >= 4:
		var cx := s.x * 0.24
		var open := clampf(t_phase() / 1.5, 0.0, 1.0)
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(Vector2(cx + (14.0 if i % 2 == 0 else -14.0) * kx * open, s.y * 0.12 + i * s.y * 0.075))
		for i in range(8, -1, -1):
			pts.append(Vector2(cx + (14.0 if i % 2 == 0 else -14.0) * kx * open + 10 * kx * open, s.y * 0.12 + i * s.y * 0.075))
		draw_circle(Vector2(cx, s.y * 0.42), 120 * kx * open, Color(0.55, 0.7, 1.0, 0.10))
		draw_colored_polygon(pts, Color(0.85, 0.92, 1.0, 0.75 + 0.2 * sin(t * 12.0)))
	# vignette
	draw_rect(Rect2(Vector2.ZERO, Vector2(s.x, 60 * ky)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(0, s.y - 46 * ky, s.x, 46 * ky), Color(0, 0, 0, 0.45))


func _ellipse(r: Rect2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := float(i) / 24.0 * TAU
		pts.append(r.get_center() + Vector2(cos(a) * r.size.x * 0.5, sin(a) * r.size.y * 0.5))
	draw_colored_polygon(pts, col)


var _phase_t0 := 0.0

func set_phase(p: int) -> void:
	phase = p
	_phase_t0 = t


func t_phase() -> float:
	return t - _phase_t0
