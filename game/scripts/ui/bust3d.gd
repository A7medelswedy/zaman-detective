class_name Bust3D
extends SubViewportContainer
## Live 3D head-and-shoulders portrait for the dialogue panel: the same dressed Actor3D the player
## sees in the world, framed by a small camera. Replaces the 2D portrait art when the 3D world is on.

var _vp: SubViewport
var _actor: Actor3D
var _id := ""


func _init() -> void:
	custom_minimum_size = Vector2(150, 150)  # match the dialogue row height so the bust never overflows the panel
	stretch = true   # the viewport follows the container size, so a bigger container means a sharper bust
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	var cam := Camera3D.new()
	cam.fov = 22.0
	_vp.add_child(cam)
	cam.position = Vector3(0.0, 1.60, 1.45)
	cam.look_at_from_position(cam.position, Vector3(0, 1.51, 0))
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2b8")
	key.light_energy = 1.1
	_vp.add_child(key)
	key.rotation_degrees = Vector3(-25, -30, 0)
	var fill := DirectionalLight3D.new()  # from the front, slightly below: opens the eye sockets
	fill.light_color = Color("fff1e0")
	fill.light_energy = 0.4
	fill.light_specular = 0.0
	_vp.add_child(fill)
	fill.rotation_degrees = Vector3(8, 15, 0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8bfa6")
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)


## Show this NPC. Returns false when there is no 3D look for the id (caller keeps the 2D art).
func show_npc(npc_id: String) -> bool:
	if not Looks3D.LOOKS.has(npc_id):
		return false
	if npc_id != _id:
		if _actor:
			_actor.queue_free()
		_actor = Actor3D.new()
		_vp.add_child(_actor)
		var look: Dictionary = Looks3D.LOOKS[npc_id].duplicate()
		look["bust"] = true  # fixed framing: scale so every head sits where the camera looks
		_actor.setup(look, "")
		_id = npc_id
	return true


func react() -> void:
	if _actor:
		_actor.react()


func set_talking(talking: bool) -> void:
	if _actor:
		_actor.play("Idle_Talking" if talking else "Idle")
