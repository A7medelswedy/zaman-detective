class_name Portrait
extends Control
## Original code-drawn NPC portrait with moods (no external assets).
## Moods match the backend schema: calm, nervous, angry, afraid, amazed, sad, proud.

const MOODS := ["calm", "nervous", "angry", "afraid", "amazed", "sad", "proud", "thinking"]

var mood: String = "calm":
	set(v):
		mood = v if v in MOODS else "calm"
		queue_redraw()
var skin: Color = Color("e3b98f")
var hair: Color = Color("3a2a1a")
var cloth: Color = Color("c2a477")


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


var blink: bool = false  # eyes closed for a moment (idle animation)
var _breath_t: float = 0.0
var _blink_in: float = 2.5


func _process(delta: float) -> void:
	# Idle life: a slow breathing bob (1px at the shoulders) and an occasional blink.
	_breath_t += delta
	_blink_in -= delta
	var was := blink
	if blink and _blink_in <= -0.12:
		blink = false
		_blink_in = randf_range(2.0, 5.0)
	elif not blink and _blink_in <= 0.0:
		blink = true
	if was != blink or int(_breath_t * 6.0) != int((_breath_t - delta) * 6.0):
		queue_redraw()


func breath_offset() -> float:
	return roundf(sin(_breath_t * 2.0))


func _draw() -> void:
	draw_rect(Rect2(0, 0, 48, 48), Color(0, 0, 0, 0.35))
	var b := breath_offset()
	draw_rect(Rect2(8, 36 - b, 32, 12 + b), cloth)  # shoulders (breathing)
	draw_rect(Rect2(14, 8, 20, 26), skin)  # face
	draw_rect(Rect2(12, 6, 24, 8), hair)  # hair
	var eye_y := 20.0
	var brow_l := Vector2(0, 0)
	var brow_r := Vector2(0, 0)
	var eye_h := 3.0
	match mood:
		"angry":
			brow_l = Vector2(0, 2)
			brow_r = Vector2(0, -2)
		"sad", "afraid":
			brow_l = Vector2(0, -2)
			brow_r = Vector2(0, 2)
			eye_h = 4.0 if mood == "afraid" else 2.0
		"amazed":
			eye_h = 5.0
		"nervous", "thinking":
			eye_h = 2.0
	if blink:
		eye_h = 1.0
	draw_rect(Rect2(18, eye_y, 4, eye_h), Color.BLACK)
	draw_rect(Rect2(26, eye_y, 4, eye_h), Color.BLACK)
	draw_line(Vector2(17, 17) + brow_l, Vector2(23, 17) - brow_l, hair, 1.0)
	draw_line(Vector2(25, 17) + brow_r, Vector2(31, 17) - brow_r, hair, 1.0)
	var mouth := Color("7a3b2e")
	match mood:
		"proud":
			draw_arc(Vector2(24, 26), 4.0, 0.2, PI - 0.2, 8, mouth, 1.0)
		"sad", "angry":
			draw_arc(Vector2(24, 31), 4.0, PI + 0.3, TAU - 0.3, 8, mouth, 1.0)
		"amazed", "afraid":
			draw_circle(Vector2(24, 29), 2.5, mouth)
		"nervous":
			draw_line(Vector2(20, 29), Vector2(28, 28), mouth, 1.0)
		_:
			draw_line(Vector2(21, 29), Vector2(27, 29), mouth, 1.0)
	if mood == "nervous" or mood == "afraid":
		draw_rect(Rect2(34, 14, 2, 4), Color("8ec9ff"))  # sweat drop
