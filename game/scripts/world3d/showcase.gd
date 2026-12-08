class_name Showcase3D
extends Node3D
## QA/Ahmed review tool: one actor on a neutral stage, camera on a yaw ring.
## ZAMAN_SHOWCASE=<look_id> ZAMAN_SHOWCASE_YAW=<deg, 0=front> ZAMAN_SHOWCASE_NAME=1
## Run: godot --rendering-driver opengl3 --path . res://scenes/showcase.tscn  (screenshot after ~20s)

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("2b2b33")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8a8a92")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = false
	add_child(sun)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mi.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("3a3a42")
	floor_mi.material_override = fm
	add_child(floor_mi)

	var ids := OS.get_environment("ZAMAN_SHOWCASE").split(",")
	var looks: Dictionary = Looks3D.LOOKS.duplicate()
	var n := ids.size()
	for i in n:
		var look_id := ids[i]
		var actor := Actor3D.new()
		actor.setup(looks.get(look_id, {}), look_id)
		add_child(actor)
		actor.position = Vector3((i - (n - 1) / 2.0) * 0.95, 0, 0)
		actor.play("Idle")

	var yaw := deg_to_rad(float(OS.get_environment("ZAMAN_SHOWCASE_YAW")))
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 30.0
	var close := OS.get_environment("ZAMAN_SHOWCASE_CLOSE") != ""  # head-and-shoulders row
	var dist := n * 1.04 if close else n * 1.12
	var aim := Vector3(0, 1.45 if close else 1.05, 0)
	if close:
		dist = n * 0.98
	cam.position = Vector3(sin(yaw) * dist, aim.y + 0.25, cos(yaw) * dist)
	cam.look_at(aim)
	cam.current = true
