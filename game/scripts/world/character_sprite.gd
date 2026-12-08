class_name CharacterSprite
extends Node2D
## Procedural character sprite (no external assets): 4 facing directions
## (down/up/left/right), idle breathing and a 4-frame walk cycle, a soft shadow
## and footstep dust. Origin = feet (y-sort friendly).

enum Dir { DOWN, UP, LEFT, RIGHT }

const WALK_FPS := 8.0

@export var body_color: Color = Color("c2a477")
@export var skin_color: Color = Color("e3b98f")
@export var hair_color: Color = Color("2b1d14")
@export var accent_color: Color = Color("1f4e8c")  # headband / sash
@export var highlight: bool = false:
	set(v):
		highlight = v
		queue_redraw()

var facing: Dir = Dir.DOWN
var walking: bool = false
var frame: int = 0  # 0..3 walk frame; idle uses frame 0 + breathing
var _t: float = 0.0
var _dust: CPUParticles2D


func _ready() -> void:
	_dust = CPUParticles2D.new()
	_dust.emitting = false
	_dust.amount = 6
	_dust.lifetime = 0.4
	_dust.one_shot = false
	_dust.local_coords = false  # leave the dust behind as we move
	_dust.direction = Vector2(0, -1)
	_dust.spread = 60.0
	_dust.gravity = Vector2.ZERO
	_dust.initial_velocity_min = 4.0
	_dust.initial_velocity_max = 10.0
	_dust.scale_amount_min = 1.0
	_dust.scale_amount_max = 2.0
	_dust.color = Color(0.85, 0.78, 0.62, 0.55)
	add_child(_dust)


func set_direction_from_vector(v: Vector2) -> void:
	if v.length() < 0.01:
		return
	if absf(v.x) > absf(v.y * 2.0):
		facing = Dir.RIGHT if v.x > 0.0 else Dir.LEFT
	else:
		facing = Dir.DOWN if v.y > 0.0 else Dir.UP


func set_walking(on: bool) -> void:
	walking = on
	if is_instance_valid(_dust):
		_dust.emitting = on
	if not on:
		frame = 0


func _process(delta: float) -> void:
	_t += delta
	if walking:
		var f := int(_t * WALK_FPS) % 4
		if f != frame:
			frame = f
			queue_redraw()
	elif int(_t * 2.0) != int((_t - delta) * 2.0):
		queue_redraw()  # idle breathing tick


## Vertical bob (px) for the current frame: walking bounces, idle breathes.
func bob() -> float:
	if walking:
		return -1.0 if frame % 2 == 1 else 0.0
	return -1.0 if int(_t * 2.0) % 2 == 1 else 0.0


## Leg offset (px) for the 4-frame cycle: [left foot, right foot].
func leg_offsets() -> Array[float]:
	if not walking:
		return [0.0, 0.0]
	match frame:
		0:
			return [-2.0, 2.0]
		2:
			return [2.0, -2.0]
		_:
			return [0.0, 0.0]


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))  # shadow
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var b := bob()
	var legs := leg_offsets()
	var side := facing == Dir.LEFT or facing == Dir.RIGHT
	# legs
	if side:
		draw_rect(Rect2(-2 + legs[0], -4, 2, 4), body_color.darkened(0.4))
		draw_rect(Rect2(0 + legs[1], -4, 2, 4), body_color.darkened(0.4))
	else:
		draw_rect(Rect2(-3, -4 + minf(legs[0], 0.0) * 0.5, 2, 4), body_color.darkened(0.4))
		draw_rect(Rect2(1, -4 + minf(legs[1], 0.0) * 0.5, 2, 4), body_color.darkened(0.4))
	# torso
	var tw := 4.0 if side else 6.0
	draw_rect(Rect2(-tw * 0.5, -12 + b, tw, 8), body_color)
	draw_rect(Rect2(-tw * 0.5, -7 + b, tw, 1), accent_color)  # sash
	# head
	draw_circle(Vector2(0, -15 + b), 3.5, skin_color)
	match facing:
		Dir.UP:
			draw_circle(Vector2(0, -15 + b), 3.5, hair_color)  # back of head
		Dir.DOWN:
			draw_rect(Rect2(-3.5, -18.5 + b, 7, 2), hair_color)
			draw_rect(Rect2(-2, -15 + b, 1, 1), Color.BLACK)
			draw_rect(Rect2(1, -15 + b, 1, 1), Color.BLACK)
		Dir.LEFT:
			draw_rect(Rect2(-3.5, -18.5 + b, 7, 2), hair_color)
			draw_rect(Rect2(-3, -15 + b, 1, 1), Color.BLACK)
		Dir.RIGHT:
			draw_rect(Rect2(-3.5, -18.5 + b, 7, 2), hair_color)
			draw_rect(Rect2(2, -15 + b, 1, 1), Color.BLACK)
	draw_rect(Rect2(-3.5, -19.5 + b, 7, 1.5), accent_color)  # headband
	if highlight:
		draw_arc(Vector2(0, -6), 11.0, 0.0, TAU, 20, Color("f3e6c4"), 1.0)
