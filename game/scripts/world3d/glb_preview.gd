class_name GlbPreview
extends Node3D
## QA review tool: render one GLB on a neutral stage, camera auto-framed on its bounds.
## ZAMAN_GLB=res://assets/3d/buildings/bazaar/Roofed_Merchant_Lodging.glb [ZAMAN_GLB_YAW=35]
## Run: godot --rendering-driver opengl3 --path . res://scenes/glb_preview.tscn  (screenshot after ~20s)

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
	plane.size = Vector2(40, 40)
	floor_mi.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("3a3a42")
	floor_mi.material_override = fm
	add_child(floor_mi)

	var path := OS.get_environment("ZAMAN_GLB")
	var ps := load(path) as PackedScene
	if ps == null:
		push_error("GlbPreview: cannot load " + path)
		return
	var n := ps.instantiate() as Node3D
	add_child(n)
	var aabb := _bounds(n, Transform3D.IDENTITY, AABB())
	print("[GLB-PREVIEW] ", path, " size=", aabb.size, " center=", aabb.get_center())

	var yaw := deg_to_rad(float(OS.get_environment("ZAMAN_GLB_YAW")) if OS.has_environment("ZAMAN_GLB_YAW") else 35.0)
	var r: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var c := aabb.get_center()
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = c + Vector3(sin(yaw), 0.55, cos(yaw)) * r * 1.7
	cam.look_at(c, Vector3.UP)
	cam.current = true

func _bounds(n: Node, xform: Transform3D, acc: AABB) -> AABB:
	if n is MeshInstance3D and n.mesh != null:
		var b: AABB = xform * n.get_aabb()
		acc = acc.merge(b) if acc.size != Vector3.ZERO or acc.position != Vector3.ZERO else b
	for ch in n.get_children():
		var xf := xform
		if ch is Node3D:
			xf = xf * ch.transform
		acc = _bounds(ch, xf, acc)
	return acc
