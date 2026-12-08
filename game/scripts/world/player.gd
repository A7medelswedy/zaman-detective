class_name Player
extends Node2D
## Isometric player: WASD/arrows move in screen space (vertical squashed 2:1 to match
## the 2:1 tile ratio), or click to walk to a point. A move is blocked if the target
## cell is not walkable (`walkable` is a Callable taking a world position -> bool).

const SPEED := 60.0
const STEP_EVERY := 0.32  # seconds between footstep sounds while walking

var _step_timer: float = 0.0

var walkable: Callable = func(_p: Vector2) -> bool: return true
var click_target: Variant = null  # Vector2 or null
var frozen: bool = false  # true while a UI panel is open
var sprite: CharacterSprite


func _ready() -> void:
	sprite = CharacterSprite.new()
	sprite.body_color = Color("d9a441")
	add_child(sprite)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_target = get_global_mouse_position()


func _physics_process(delta: float) -> void:
	if frozen:
		click_target = null
		sprite.set_walking(false)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		click_target = null
	elif click_target != null:
		var to: Vector2 = click_target - global_position
		if to.length() < 2.0:
			click_target = null
		else:
			dir = to.normalized()
	if dir == Vector2.ZERO:
		sprite.set_walking(false)
		return
	sprite.set_direction_from_vector(dir)
	sprite.set_walking(true)
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = STEP_EVERY
		Sound.play_sfx("step")
	var step := Vector2(dir.x, dir.y * 0.5) * SPEED * delta
	var target := global_position + step
	if walkable.call(target):
		global_position = target
	elif walkable.call(global_position + Vector2(step.x, 0)):
		global_position += Vector2(step.x, 0)  # slide along edges
	elif walkable.call(global_position + Vector2(0, step.y)):
		global_position += Vector2(0, step.y)
	else:
		click_target = null
