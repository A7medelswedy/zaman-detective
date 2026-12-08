class_name PortalSwirl
extends Control
## V8.4: animated time-portal for the title screen. Procedural (own work, CC0):
## counter-rotating dotted rings + a pulsing core, drawn in _draw (cheap on web).

var t: float = 0.0
var base_color := Color(0.95, 0.75, 0.3)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func ring_points(ring: int) -> int:
	return 12 + ring * 6


func _draw() -> void:
	var c := size * 0.5
	var r_max: float = minf(size.x, size.y) * 0.5
	for ring in range(5):
		var r: float = r_max * (0.35 + ring * 0.13)
		var dir: float = 1.0 if ring % 2 == 0 else -1.0
		var n := ring_points(ring)
		for i in range(n):
			var a: float = dir * t * (0.5 + ring * 0.15) + TAU * i / n
			var p := c + Vector2(cos(a), sin(a) * 0.9) * r
			var col := base_color.lerp(Color(0.4, 0.6, 1.0), ring / 4.0)
			col.a = 0.35 + 0.25 * sin(t * 2.0 + i)
			draw_circle(p, 1.5 + ring * 0.3, col)
	var pulse: float = 0.8 + 0.2 * sin(t * 3.0)
	draw_circle(c, r_max * 0.3 * pulse, Color(base_color, 0.18))
	draw_circle(c, r_max * 0.15 * pulse, Color(1, 0.95, 0.8, 0.25))
