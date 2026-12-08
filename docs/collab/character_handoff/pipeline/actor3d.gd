class_name Actor3D
extends Node3D
## A rigged person (CC0 Quaternius mannequin + Universal Animation Library clips), dressed in code.
## Clothes are a height-banded shader on the one body mesh plus a few simple meshes (kilt, headgear).

const BODY := "res://assets/3d/characters/mannequin_m.glb"
const ANIMS := "res://assets/3d/anims/ual1.glb"
const UBC_DIR := "res://assets/3d/characters/ubc/"  # Quaternius Universal Base Characters, CC0
const USE_UBC := true  # false = the older plain mannequin
const UBC_HEAD := Vector3(0.0, 1.5998, -0.0174)  # Head bone rest position in the UBC skeleton
const HEAD_Y := 1.5687  # rest height of the Head bone in the mannequin
const FACE_KIT := "res://assets/3d/props/face_kit.glb"
const SKELETON_PATH := "Armature/Skeleton3D"
const FONT := preload("res://assets/fonts/Cairo.ttf")

## Garment layer: a copy of the body mesh pushed out a little along its normals, drawn only inside a
## height band. It is skinned to the same skeleton, so it moves with every animation and always fits.
const CLOTH_SHADER := """
shader_type spatial;
uniform vec3 cloth : source_color = vec3(0.9, 0.85, 0.7);
uniform vec3 trim : source_color = vec3(0.2, 0.3, 0.6);
uniform float y_min = 0.8;
uniform float y_max = 1.5;
uniform float sleeves = 0.0;
uniform float inflate = 0.012;
varying vec3 lp;
void vertex() { lp = VERTEX; VERTEX += NORMAL * inflate; }
void fragment() {
	float y = lp.y;
	bool arm = abs(lp.x) > 0.24 && y > 1.0;
	if (y < y_min || y > y_max || (arm && sleeves < 0.5 && abs(lp.x) > 0.30)) { discard; }
	float weave = sin(lp.x * 260.0) * sin(lp.y * 260.0) * 0.05 + sin(lp.y * 90.0 + lp.x * 40.0) * 0.03;
	vec3 c = cloth * (1.0 + weave);
	if (y < y_min + 0.07 || y > y_max - 0.05) { c = trim; }
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
"""

const SHADER := """
shader_type spatial;
uniform vec3 skin : source_color = vec3(0.7, 0.5, 0.35);
uniform vec3 cloth : source_color = vec3(0.9, 0.85, 0.7);
uniform vec3 cloth2 : source_color = vec3(0.2, 0.3, 0.6);
uniform float torso_cloth = 1.0;
uniform float legs_cloth = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 c = skin;
	float y = lp.y;
	if (y > 0.80 && y < 1.56 && (torso_cloth > 0.5)) { c = (abs(lp.x) > 0.26 && y > 1.05) ? skin : cloth; }
	if (y > 0.80 && y < 0.98 && torso_cloth > 0.5) { c = cloth2; }
	if (y >= 0.12 && y <= 0.80 && legs_cloth > 0.5) { c = cloth2; }
	ALBEDO = c;
	ROUGHNESS = 0.85;
}
"""

static var _clips: Dictionary = {}  # name -> Animation, retargeted once

var model: Node3D
var anim: AnimationPlayer
var look: Dictionary = {}
var label: Label3D
var _clip := ""


static func _clip_library() -> Dictionary:
	if not _clips.is_empty():
		return _clips
	var src: Node = (load(ANIMS) as PackedScene).instantiate()
	var player: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	for n: String in ["Idle", "Idle_Talking", "Walk", "Interact", "Sitting_Idle", "Sitting_Talking", "Idle_Torch", "Jog_Fwd", "Sprint"]:
		var a: Animation = player.get_animation(n).duplicate()
		for i in range(a.get_track_count() - 1, -1, -1):
			var p := str(a.track_get_path(i))
			var bone := p.get_slice("/", p.get_slice_count("/") - 1)
			a.track_set_path(i, NodePath("%s:%s" % [SKELETON_PATH, bone]))
		a.loop_mode = Animation.LOOP_LINEAR if n != "Interact" else Animation.LOOP_NONE
		_clips[n] = a
	src.free()
	return _clips


func setup(p_look: Dictionary, display_name: String = "") -> void:
	look = p_look
	if USE_UBC:
		_setup_ubc()
	else:
		_setup_mannequin()
	_finish(display_name)


## Realistic CC0 base body (male or female) with real face, eyes, brows, hair and a skinned garment layer.
func _setup_ubc() -> void:
	var female := bool(look.get("female", false))
	model = (load(UBC_DIR + ("Superhero_Female_FullBody.gltf" if female else "Superhero_Male_FullBody.gltf")) as PackedScene).instantiate()
	# the pack is a muscular "superhero" build, so slim it a little for ordinary people;
	# "build" varies body width per character (slim 0.88 .. heavy 1.18) so silhouettes differ
	var b := float(look.get("build", 1.0))
	model.scale = Vector3(0.93 * b, 1.0, 0.93 * b) * float(look.get("height", 1.0))
	add_child(model)
	var sk: Skeleton3D = model.get_node(SKELETON_PATH)
	var hs := float(look.get("head", 1.0))  # head size varies per character too
	if absf(hs - 1.0) > 0.01:
		var hb := sk.find_bone("Head")
		if hb >= 0:
			sk.set_bone_pose_scale(hb, Vector3.ONE * hs)
	# body PROPORTIONS per person: shoulders, limbs, belly, stoop — not one body in different clothes
	var sh := float(look.get("shoulders", 1.0))
	if absf(sh - 1.0) > 0.01:
		for bn in ["clavicle_l", "clavicle_r", "spine_03"]:
			var bi := sk.find_bone(bn)
			if bi >= 0:
				sk.set_bone_pose_scale(bi, Vector3(sh, 1.0, 1.0))
	var legs := float(look.get("legs", 1.0))
	if absf(legs - 1.0) > 0.01:
		for bn in ["thigh_l", "thigh_r", "calf_l", "calf_r"]:
			var bi := sk.find_bone(bn)
			if bi >= 0:
				sk.set_bone_pose_scale(bi, Vector3(1.0, legs, 1.0))
	var belly := float(look.get("belly", 1.0))
	if absf(belly - 1.0) > 0.01:
		var bi := sk.find_bone("spine_02")
		if bi >= 0:
			sk.set_bone_pose_scale(bi, Vector3(belly, 1.0, belly))
	var stoop := float(look.get("stoop", 0.0))  # degrees forward, elders lean
	if absf(stoop) > 0.5:
		var bi := sk.find_bone("spine_01")
		if bi >= 0:
			sk.set_bone_pose_rotation(bi, Quaternion(Vector3.RIGHT, deg_to_rad(stoop)))
	var body: MeshInstance3D = null
	for c in sk.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("Super"):
			body = c
	var skin := Color(str(look.get("skin", "#b07a52")))
	if body != null:
		var mat := (body.get_active_material(0).duplicate() as StandardMaterial3D)
		mat.albedo_color = skin.lerp(Color.WHITE, 0.35)
		body.set_surface_override_material(0, mat)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_garment(sk, body)
	# the pack ships light-grey brows; close-ups read them as white, so tint them with the hair
	for extra in model.find_children("*", "MeshInstance3D", true, false):
		var mi := extra as MeshInstance3D
		if str(mi.name).begins_with("Eyebrows"):
			var em := StandardMaterial3D.new()
			em.albedo_color = Color(str(look.get("hair", "#1b1612"))).lerp(Color.WHITE, 0.08)
			em.roughness = 0.85
			mi.set_surface_override_material(0, em)
	_ubc_hair(sk, female)
	_dress_rigid()


func _garment(sk: Skeleton3D, body: MeshInstance3D) -> void:
	var tunic: bool = look.get("tunic", false) or look.get("robe", false)
	var trousers: bool = look.get("trousers", false)
	if not tunic and not trousers and not look.get("kilt", false):
		return
	var sh := Shader.new()
	sh.code = CLOTH_SHADER
	var layers: Array = []
	if tunic:
		# tunic band length and sleeves vary per person: a knee tunic, a vest and a full robe
		# are different garments, not one garment recoloured
		var sleeves := float(look.get("sleeves", 1.0 if look.get("robe", false) else 0.0))
		layers.append([float(look.get("tunic_ymin", 0.80)), float(look.get("tunic_ymax", 1.46)), sleeves, 0.02])
	if trousers:
		layers.append([0.12, 0.98, 0.0, 0.010])
	if look.get("kilt", false) and not tunic:
		layers.append([float(look.get("kilt_ymin", 0.58)), 0.98, 0.0, 0.03])   # wrapped kilt: kilt_ymin sets the length
	for l: Array in layers:
		var g := MeshInstance3D.new()
		g.mesh = body.mesh
		g.skin = body.skin
		g.skeleton = body.skeleton
		sk.add_child(g)
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("cloth", Color(str(look.get("cloth", "#e8dcc0"))))
		m.set_shader_parameter("trim", Color(str(look.get("cloth2", "#3a5fb5"))))
		m.set_shader_parameter("y_min", l[0])
		m.set_shader_parameter("y_max", l[1])
		m.set_shader_parameter("sleeves", l[2])
		m.set_shader_parameter("inflate", l[3])
		g.material_override = m


## Hair and beard: real meshes pinned to the Head bone. Headgear types that are cloth (turban, nemes, scarf,
## wig) are drawn over a bald head by _dress_rigid, so only plain hair types add a hair mesh here.
func _ubc_hair(sk: Skeleton3D, female: bool) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	sk.add_child(ba)
	var parts: Array = []
	match str(look.get("headgear", "none")):
		"hair":
			parts.append("Hair_Buzzed" if not female else "Hair_BuzzedFemale")  # full-scalp base: bare skull showed from behind
			parts.append("Hair_SimpleParted")
		"long_hair":
			parts.append("Hair_BuzzedFemale" if female else "Hair_Buzzed")  # base under the crown cover
			parts.append("Hair_SimpleParted")
			parts.append("Hair_Long")
		"wig":
			parts.append("Hair_Buzzed")  # wig base: skull showed from behind
			parts.append("Hair_SimpleParted")
		"scarf":   # a draped headcloth: the hair mesh, coloured as cloth
			parts.append("Hair_Buzzed")
			parts.append("Hair_SimpleParted")
		"imama", "kufi", "khimar", "turban", "turban2", "nemes":   # cloth headgear over a full scalp, no bare skull from behind
			parts.append("Hair_BuzzedFemale" if female else "Hair_Buzzed")
		"headband":   # short hair under the band
			parts.append("Hair_BuzzedFemale" if female else "Hair_Buzzed")
			parts.append("Hair_SimpleParted")
	if look.get("beard", false):
		parts.append("Hair_Beard")
	# no hair0 eyebrow parts: the UBC body carries its own brows (tinted in _setup_ubc), and a second
	# set lands on the cheeks in close-ups
	var hair_col := Color(str(look.get("hair", "#1b1612")))
	if str(look.get("headgear", "")) == "scarf":
		hair_col = Color(str(look.get("cloth", "#e8dcc0")))
	for part: String in parts:
		var n := (load(UBC_DIR + "hair0/%s.gltf" % part) as PackedScene).instantiate() as Node3D
		ba.add_child(n)
		n.position = -UBC_HEAD
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var hm := (mi as MeshInstance3D).get_active_material(0)
			if hm is StandardMaterial3D:
				var d := hm.duplicate() as StandardMaterial3D
				d.albedo_color = hair_col.lerp(Color.WHITE, 0.15)
				(mi as MeshInstance3D).set_surface_override_material(0, d)
			else:  # no usable material: default white reads as white brows in close-ups
				var d2 := StandardMaterial3D.new()
				d2.albedo_color = hair_col.lerp(Color.WHITE, 0.15)
				d2.roughness = 0.8
				(mi as MeshInstance3D).set_surface_override_material(0, d2)


func _setup_mannequin() -> void:
	model = (load(BODY) as PackedScene).instantiate()
	model.scale = Vector3.ONE * float(look.get("height", 1.0))
	add_child(model)
	var sk: Skeleton3D = model.get_node(SKELETON_PATH)
	var mesh: MeshInstance3D = sk.get_child(0) as MeshInstance3D
	var sh := Shader.new()
	sh.code = SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("skin", Color(str(look.get("skin", "#b07a52"))))
	sm.set_shader_parameter("cloth", Color(str(look.get("cloth", "#e8dcc0"))))
	sm.set_shader_parameter("cloth2", Color(str(look.get("cloth2", "#3a5fb5"))))
	sm.set_shader_parameter("torso_cloth", 1.0 if look.get("tunic", false) else 0.0)
	sm.set_shader_parameter("legs_cloth", 1.0 if look.get("trousers", false) else 0.0)
	mesh.material_override = sm
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dress()


func _finish(display_name: String) -> void:
	anim = AnimationPlayer.new()
	model.add_child(anim)
	anim.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	var clips := _clip_library()
	for n: String in clips:
		lib.add_animation(n, clips[n])
	anim.add_animation_library("", lib)
	play("Idle")
	if display_name != "":
		label = Label3D.new()
		label.text = display_name
		label.font = FONT
		label.font_size = 28
		label.pixel_size = 0.0075
		label.outline_size = 10
		label.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
		label.modulate = Color("fff0c8")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false   # world occludes far labels; no screen clutter
		label.position = Vector3(0, 2.15 * float(look.get("height", 1.0)), 0)
		add_child(label)


func play(clip: String) -> void:
	if clip == _clip or anim == null:
		return
	_clip = clip
	anim.play(clip, 0.2)


var _carry: Node3D = null

## A carried parcel (crate/jar) while the NPC hauls goods between spots.
func set_carry(on: bool, col: Color = Color("a8643a")) -> void:
	if on and _carry == null:
		_carry = Node3D.new()
		model.add_child(_carry)
		Builder3D.box(_carry, Vector3(0.34, 0.26, 0.3), Vector3(0, 1.02, 0.34), col)
	elif not on and _carry != null:
		_carry.queue_free()
		_carry = null


## A node that follows the Head bone, so face and headgear turn with the head animation.
func _head_attach() -> Node3D:
	var sk: Skeleton3D = model.get_node(SKELETON_PATH)
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	sk.add_child(ba)
	return ba


## Rigid extras for the UBC body: robe skirt, cloth headgear and handheld props. No face kit (the body has a face).
func _dress_rigid() -> void:
	var cloth := Color(str(look.get("cloth", "#e8dcc0")))
	var trim := Color(str(look.get("cloth2", "#3a5fb5")))
	var hair := Color(str(look.get("hair", "#1b1612")))
	var h: float = float(look.get("height", 1.0))
	if look.get("robe", false):
		# robe shape varies per person: flare and length make a jubba read different from a plain galabeya
		var flare := float(look.get("robe_flare", 0.33))
		var rlen := float(look.get("robe_len", 0.80))
		var r := Builder3D.cyl(model, 0.20, flare, rlen, Vector3(0, 0.0, 0), cloth, 12)
		r.scale = Vector3(1.0, 1.0, 0.92)
		if look.get("robe_panel", false):   # contrast front panel: the jubba's open-front trim line
			var panel := Builder3D.box(model, Vector3(0.10, rlen * 0.92, 0.02), Vector3(0, rlen * 0.47, flare * 0.84), trim)
			panel.rotation.x = -0.06
		if look.get("collar", false):   # investigator coat: collar + shoulder line tidy the cloak
			Builder3D.cyl(model, 0.13, 0.175, 0.08, Vector3(0, 1.36, 0), trim, 12).scale = Vector3(1.0, 1.0, 0.8)
	if look.get("coat", false):   # open over-coat (kaftan/qaba): contrast layer over the upper robe
		var c := Builder3D.cyl(model, 0.24, 0.35, 0.58, Vector3(0, 0.48, 0), trim, 12)
		c.scale = Vector3(1.0, 1.0, 0.88)
	if look.get("cape", false):   # noble's drape hanging down the back (officials' statues)
		var cp := Builder3D.box(model, Vector3(0.40, 0.60, 0.025), Vector3(0, 0.98, -0.20), trim)
		cp.rotation.x = 0.12
	if look.get("mantle", false):   # official's shoulder mantle ring (or thick fur collar)
		var mt := Builder3D.cyl(model, 0.19, 0.30, 0.16, Vector3(0, 1.28, 0), trim, 12)
		mt.scale = Vector3(1.0, 1.0, 0.80)
	if look.get("apron", false):   # work apron: front panel from the waist, lighter than the dress
		var ap := Builder3D.box(model, Vector3(0.20, 0.40, 0.02), Vector3(0, 0.48, 0.265), cloth.lightened(0.22))
		ap.rotation.x = -0.15
	if look.get("pouch", false):   # belt + belt pouch (gatherer, merchant, muhtasib's measures)
		Builder3D.cyl(model, 0.21, 0.22, 0.05, Vector3(0, 0.78, 0), Color("4a3018"), 12).scale = Vector3(1, 1, 0.82)
		Builder3D.box(model, Vector3(0.12, 0.14, 0.06), Vector3(0.14, 0.68, 0.17), Color("6b4a2b"))
	if look.get("penbox", false):   # scribe's pen case (dawat) at the belt + a reed pen (period scribes carried one)
		Builder3D.cyl(model, 0.205, 0.215, 0.05, Vector3(0, 0.78, 0), Color("3a2c1c"), 12).scale = Vector3(1, 1, 0.82)
		Builder3D.box(model, Vector3(0.20, 0.05, 0.06), Vector3(-0.02, 0.76, 0.19), Color("8a6a3a"))
		Builder3D.cyl(model, 0.008, 0.008, 0.16, Vector3(0.10, 0.72, 0.20), Color("d9c27a"), 6, Vector3(0, 0, 70))
	if look.get("bandolier", false):   # bone-bead bandolier across the chest (prehistoric beads)
		var bd := Builder3D.box(model, Vector3(0.07, 0.64, 0.02), Vector3(0.02, 1.10, 0.165), Color("e8dcc0"))
		bd.rotation = Vector3(0.0, 0.28, -0.55)
	if look.get("shoulder_pad", false):   # one-shoulder fur pad (hunter's throwing shoulder)
		Builder3D.box(model, Vector3(0.17, 0.09, 0.18), Vector3(0.18, 1.46, 0.0), Color("5a3a22"), Vector3(0, 0, -8))
	var hd := _head_attach()
	var top := 1.80 - HEAD_Y
	match str(look.get("headgear", "none")):
		"nemes":
			Builder3D.cyl(hd, 0.13, 0.16, 0.22, Vector3(0, top - 0.03, -0.035), trim, 10).scale = Vector3(1.2, 1.0, 1.05)
		"turban":
			Builder3D.sphere(hd, 0.15, Vector3(0, top + 0.0, -0.02), cloth.lightened(0.15), 0.62)
			Builder3D.sphere(hd, 0.12, Vector3(0, top + 0.08, -0.02), trim, 0.55)
		"imama":   # judge's formal turban: tall cap over a wide wrap, cloth tail down the back (Maqrizi's qadi dress)
			Builder3D.sphere(hd, 0.165, Vector3(0, top - 0.01, -0.02), cloth.lightened(0.08), 0.60)
			Builder3D.cyl(hd, 0.105, 0.125, 0.12, Vector3(0, top + 0.04, -0.02), trim, 12)
			Builder3D.box(hd, Vector3(0.07, 0.26, 0.015), Vector3(0, top - 0.16, -0.145), cloth.lightened(0.08))
		"kufi":   # close-fitting scribe's cap: low band + small crown, no wrap
			Builder3D.cyl(hd, 0.118, 0.125, 0.07, Vector3(0, top + 0.02, -0.02), trim, 12)
			Builder3D.sphere(hd, 0.118, Vector3(0, top + 0.075, -0.02), trim, 0.45)
		"khimar":   # woman's veil covering hair and draping the shoulders (Fatimid women)
			Builder3D.sphere(hd, 0.155, Vector3(0, top - 0.01, -0.035), cloth, 0.72)
			var kh := Builder3D.cyl(hd, 0.14, 0.26, 0.34, Vector3(0, top - 0.42, -0.06), cloth, 12)
			kh.scale = Vector3(1.0, 1.0, 0.85)
		"turban2":   # low flat wrap with a short back tail (market/watchman style, not the round turban)
			Builder3D.sphere(hd, 0.155, Vector3(0, top - 0.01, -0.02), cloth.lightened(0.08), 0.52)
			Builder3D.box(hd, Vector3(0.05, 0.18, 0.015), Vector3(0.06, top - 0.12, -0.14), cloth.lightened(0.08))
		"headband":   # bare head with a cloth band (foreman/sailor)
			Builder3D.cyl(hd, 0.124, 0.124, 0.05, Vector3(0, top - 0.06, -0.02), trim, 12)
		"brimhat":   # period-neutral field hat: wide flat brim + low tapered crown, fedora-like silhouette
			Builder3D.cyl(hd, 0.20, 0.20, 0.038, Vector3(0, top - 0.04, -0.02), trim, 16)
			Builder3D.cyl(hd, 0.10, 0.12, 0.10, Vector3(0, top + 0.01, -0.02), trim, 14)
			Builder3D.cyl(hd, 0.121, 0.123, 0.026, Vector3(0, top - 0.015, -0.02), cloth, 14)
	if look.get("beard_long", false):   # longer full beard under the mesh beard (elders, the qadi)
		Builder3D.sphere(hd, 0.055, Vector3(0, top - 0.21, 0.03), hair, 1.2)
	if look.get("leopard", false):   # sem-priest leopard pelt: spotted sash from shoulder to hip (source: sem-priest regalia)
		var sash := Builder3D.box(model, Vector3(0.13, 0.74, 0.02), Vector3(0.02, 1.06, 0.165), Color("c8a860"))
		sash.rotation = Vector3(0.0, 0.28, 0.55)
		var lm := ShaderMaterial.new()
		var ls := Shader.new()
		ls.code = """shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec2 g = vec2(lp.x * 46.0, lp.y * 18.0);
	float spot = smoothstep(0.45, 0.7, sin(g.x + sin(g.y * 1.7)) * sin(g.y * 1.3 + sin(g.x * 0.9)));
	ALBEDO = mix(vec3(0.80, 0.64, 0.36), vec3(0.15, 0.10, 0.06), spot * 0.9);
	ROUGHNESS = 0.9;
}"""
		lm.shader = ls
		sash.material_override = lm
	if look.get("sash", false):   # scribe/official diagonal sash, plain era colour
		var s2 := Builder3D.box(model, Vector3(0.10, 0.70, 0.018), Vector3(0.02, 1.06, 0.165), trim)
		s2.rotation = Vector3(0.0, 0.28, 0.55)
	if look.get("usekh", false):   # usekh broad collar: two stacked bands at the neck (Egyptian formal wear)
		Builder3D.cyl(model, 0.145, 0.17, 0.05, Vector3(0, 1.40, 0.01), trim, 14).scale = Vector3(1, 1, 0.85)
		Builder3D.cyl(model, 0.115, 0.148, 0.05, Vector3(0, 1.44, 0.01), Color("c23a2e"), 14).scale = Vector3(1, 1, 0.85)
	if look.get("pelt", false):   # hunter's fur pelt worn as a diagonal sash (prehistoric)
		var p := Builder3D.box(model, Vector3(0.14, 0.66, 0.025), Vector3(-0.02, 1.08, 0.16), Color("6a4a2c"))
		p.rotation = Vector3(0.0, -0.22, -0.55)
	if look.get("shawl", false):   # woven shawl over the shoulders
		var sh := Builder3D.box(model, Vector3(0.42, 0.30, 0.06), Vector3(0, 1.24, -0.10), cloth.lightened(0.12))
		sh.rotation.x = -0.15
	if look.get("headband", false):   # thin band (linen or bone beads) around the crown
		Builder3D.cyl(_head_attach(), 0.128, 0.128, 0.030, Vector3(0, 1.80 - HEAD_Y - 0.035, -0.02), trim, 14)
	if look.get("sidelock", false):   # sidelock of youth: one braid at the right temple (Egyptian children)
		Builder3D.cyl(_head_attach(), 0.018, 0.014, 0.22, Vector3(0.10, 1.80 - HEAD_Y - 0.16, 0.0), hair, 6)
	# facial identity marks on the Head bone: kohl, wrinkles, scars, earrings — each person reads different
	var ftop := 1.80 - HEAD_Y
	if look.get("kohl", false):   # kohl eyeliner: worn by men and women in pharaonic Egypt
		for sx in [-1.0, 1.0]:
			var k := Builder3D.box(hd, Vector3(0.045, 0.010, 0.012), Vector3(sx * 0.048, ftop - 0.075, 0.115), Color("14100c"))
			k.rotation.z = sx * -0.35
	if look.get("wrinkles", false):   # age lines across the forehead
		Builder3D.box(hd, Vector3(0.085, 0.006, 0.010), Vector3(0, ftop - 0.035, 0.112), Color("3a2a1c"))
		Builder3D.box(hd, Vector3(0.075, 0.006, 0.010), Vector3(0, ftop - 0.055, 0.118), Color("3a2a1c"))
	if look.get("scar", false):   # old scar on the left cheek
		var sc := Builder3D.box(hd, Vector3(0.008, 0.045, 0.010), Vector3(-0.055, ftop - 0.10, 0.105), Color("7a4030"))
		sc.rotation.z = 0.5
	if look.get("earrings", false):   # gold ear studs
		for sx in [-1.0, 1.0]:
			Builder3D.sphere(hd, 0.012, Vector3(sx * 0.115, ftop - 0.11, 0.01), Color("e0b040"), 8)
	if look.get("satchel", false):   # leather case bag at the hip, strap across the chest
		Builder3D.box(model, Vector3(0.24, 0.18, 0.09), Vector3(0.27, 0.72, -0.02), Color("5a3d22"))
		var strap := Builder3D.box(model, Vector3(0.05, 0.62, 0.02), Vector3(0.02, 1.18, 0.17), Color("4a3018"))
		strap.rotation.z = 0.6
		# the magnifier hangs off the bag: ring + handle
		Builder3D.cyl(model, 0.05, 0.05, 0.015, Vector3(0.27, 0.60, 0.04), Color("c8b070"), 12, Vector3(90, 0, 0))
		Builder3D.cyl(model, 0.012, 0.012, 0.09, Vector3(0.27, 0.53, 0.04), Color("6b4a2b"), 6)
	match str(look.get("prop", "")):
		"notebook":   # field notebook in hand: dark cover, pale page block
			Builder3D.box(model, Vector3(0.16, 0.045, 0.22), Vector3(-0.32, 0.95, 0.22), Color("3a2c1c"))
			Builder3D.box(model, Vector3(0.14, 0.02, 0.19), Vector3(-0.32, 0.985, 0.22), Color("e7dcc0"))
		"staff":
			Builder3D.cyl(model, 0.025, 0.025, 2.0, Vector3(0.45, 0.0, 0.15), Color("6b4a2b"), 6)
		"scroll":
			Builder3D.cyl(model, 0.06, 0.06, 0.34, Vector3(-0.32, 0.95, 0.22), Color("e7d6a8"), 8, Vector3(0, 0, 90))
		"jar":   # amphora held on the hip: squashed body + neck + lip + foot (a bare sphere read as a floating ball)
			Builder3D.sphere(model, 0.17, Vector3(0.26, 0.88, 0.16), Color("a8643a"), 0.82)
			Builder3D.cyl(model, 0.05, 0.07, 0.12, Vector3(0.26, 1.04, 0.16), Color("a8643a"), 8)
			Builder3D.cyl(model, 0.075, 0.075, 0.03, Vector3(0.26, 1.11, 0.16), Color("8a4f2c"), 8)
			Builder3D.cyl(model, 0.05, 0.03, 0.08, Vector3(0.26, 0.72, 0.16), Color("8a4f2c"), 8)
		"spear":
			Builder3D.cyl(model, 0.02, 0.02, 2.1, Vector3(0.5, 0.0, 0.1), Color("6b4a2b"), 6)
			Builder3D.cyl(model, 0.0, 0.05, 0.22, Vector3(0.5, 2.1, 0.1), Color("9a9189"), 6)


func _dress() -> void:
	var h: float = float(look.get("height", 1.0))
	var cloth := Color(str(look.get("cloth", "#e8dcc0")))
	var trim := Color(str(look.get("cloth2", "#3a5fb5")))
	var hair := Color(str(look.get("hair", "#1b1612")))
	if look.get("kilt", false):
		var k := Builder3D.cyl(model, 0.20, 0.30, 0.52, Vector3(0, 0.46, 0), cloth, 10)
		k.scale = Vector3(1.0, 1.0, 0.8)
		Builder3D.cyl(model, 0.205, 0.205, 0.06, Vector3(0, 0.93, 0), trim, 10).scale = Vector3(1, 1, 0.8)
	if look.get("robe", false):
		var r := Builder3D.cyl(model, 0.21, 0.36, 1.0, Vector3(0, 0.0, 0), cloth, 10)
		r.scale = Vector3(1.0, 1.0, 0.92)
	_adorn(trim)
	var hd := _head_attach()
	_face(hd)
	var head := str(look.get("headgear", "none"))
	var top := 1.80 - HEAD_Y
	match head:
		"wig":   # Egyptian bob
			var w := Builder3D.cyl(hd, 0.13, 0.15, 0.22, Vector3(0, top - 0.02, -0.035), hair, 10)
			w.scale = Vector3(1.15, 1.0, 1.1)
		"nemes":   # striped royal/priestly headcloth
			Builder3D.cyl(hd, 0.13, 0.16, 0.22, Vector3(0, top - 0.03, -0.035), trim, 8).scale = Vector3(1.2, 1.0, 1.05)
		"turban":
			Builder3D.sphere(hd, 0.15, Vector3(0, top + 0.0, -0.02), cloth.lightened(0.15), 0.62)
			Builder3D.sphere(hd, 0.12, Vector3(0, top + 0.08, -0.02), trim, 0.55)
		"hair":
			Builder3D.sphere(hd, 0.125, Vector3(0, top + 0.01, -0.025), hair, 0.78)
		"long_hair":
			Builder3D.sphere(hd, 0.125, Vector3(0, top + 0.01, -0.025), hair, 0.78)
			Builder3D.cyl(hd, 0.09, 0.11, 0.36, Vector3(0, top - 0.26, -0.09), hair, 8)
		"scarf":
			Builder3D.sphere(hd, 0.135, Vector3(0, top + 0.0, -0.025), cloth, 0.72)
	if look.get("beard", false):
		Builder3D.sphere(hd, 0.07, Vector3(0, top - 0.14, 0.05), hair, 0.9)
	match str(look.get("prop", "")):
		"staff":
			Builder3D.cyl(model, 0.025, 0.025, 2.0, Vector3(0.45, 0.0, 0.15), Color("6b4a2b"), 6)
		"scroll":
			Builder3D.cyl(model, 0.06, 0.06, 0.34, Vector3(-0.32, 0.95, 0.22), Color("e7d6a8"), 8, Vector3(0, 0, 90))
		"jar":   # amphora held on the hip: squashed body + neck + lip + foot (a bare sphere read as a floating ball)
			Builder3D.sphere(model, 0.17, Vector3(0.26, 0.88, 0.16), Color("a8643a"), 0.82)
			Builder3D.cyl(model, 0.05, 0.07, 0.12, Vector3(0.26, 1.04, 0.16), Color("a8643a"), 8)
			Builder3D.cyl(model, 0.075, 0.075, 0.03, Vector3(0.26, 1.11, 0.16), Color("8a4f2c"), 8)
			Builder3D.cyl(model, 0.05, 0.03, 0.08, Vector3(0.26, 0.72, 0.16), Color("8a4f2c"), 8)
		"spear":
			Builder3D.cyl(model, 0.02, 0.02, 2.1, Vector3(0.5, 0.0, 0.1), Color("6b4a2b"), 6)
			Builder3D.cyl(model, 0.0, 0.05, 0.22, Vector3(0.5, 2.1, 0.1), Color("9a9189"), 6)


## Simple stylized face (eyes, brows, nose, mouth) so the blank mannequin head reads as a person.
func _face(hd: Node3D) -> void:
	var dark := Color("1a120c")
	var skin := Color(str(look.get("skin", "#b07a52")))
	var hy := 1.71 - HEAD_Y
	var fz := 0.098
	# Nose, ears, brow and lips come from the Blender-built kit (tools/blender/face_kit.py), tinted per person.
	var kit: Node3D = (load(FACE_KIT) as PackedScene).instantiate()
	hd.add_child(kit)
	kit.position = Vector3(0, 0, 0)
	for m: Node in kit.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var tone := skin
		if mi.name.begins_with("Lips"):
			tone = skin.darkened(0.35).lerp(Color("8a3a30"), 0.4)
		elif mi.name.begins_with("Brow"):
			tone = Color(str(look.get("hair", "#1b1612")))
		elif mi.name.begins_with("Nose") or mi.name.begins_with("Ear"):
			tone = skin.darkened(0.04)
		mi.material_override = Builder3D.mat(tone)
	for side: float in [-1.0, 1.0]:
		Builder3D.sphere(hd, 0.017, Vector3(side * 0.04, hy + 0.012, fz), Color("f4eee0"), 0.8)
		Builder3D.sphere(hd, 0.009, Vector3(side * 0.04, hy + 0.012, fz + 0.012), dark, 1.0)


## Collar, belt knot and arm bands, so bare torsos do not read as bare mannequins.
func _adorn(trim: Color) -> void:
	var gold := Color("e0b040")
	var collar := Builder3D.cyl(model, 0.20, 0.27, 0.10, Vector3(0, 1.47, 0.0), trim if not look.get("robe", false) else gold, 12)
	collar.scale = Vector3(1.0, 1.0, 0.7)
	Builder3D.cyl(model, 0.215, 0.215, 0.025, Vector3(0, 1.43, 0.0), gold, 12).scale = Vector3(1, 1, 0.72)
	for side: float in [-1.0, 1.0]:
		Builder3D.cyl(model, 0.055, 0.055, 0.07, Vector3(side * 0.36, 1.18, 0.0), gold, 8)
	if look.get("kilt", false) and not look.get("tunic", false):
		var sash := Builder3D.box(model, Vector3(0.09, 0.62, 0.05), Vector3(0.04, 1.22, 0.17), look.get("cloth", "#e8dcc0") if false else Color(str(look.get("cloth", "#e8dcc0"))), Vector3(0, 0, 38))
		sash.scale = Vector3(1, 1, 1)


func face_to(target: Vector3) -> void:
	var d := target - global_position
	if d.length() > 0.1:
		rotation.y = atan2(d.x, d.z)
