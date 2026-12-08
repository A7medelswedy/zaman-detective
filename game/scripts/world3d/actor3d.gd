class_name Actor3D
extends Node3D
## One person of the cast: an individually built body, face and costume (MakeHuman CC0 data +
## tools/blender/make_characters.py) with the CC0 Universal Animation Library clips baked on its skeleton.

const CAST_DIR := "res://assets/3d/characters/cast/%s.gltf"
const FALLBACK := "detective"  # an id with no model of its own still shows a person
const SKELETON_PATH := "Armature/Skeleton3D"
const FONT := preload("res://assets/fonts/Cairo.ttf")
const BASE_HEIGHT := 1.76  # metres of a person with look "height" 1.0
const HEAD_RATIO := 0.87   # head bone height / body height
const BUST_HEAD_Y := 1.58  # where the dialogue bust camera expects the head bone
const LOOPS: PackedStringArray = ["Idle", "Idle_Talking", "Walk", "Walk_Formal", "Interact",
	"Sitting_Idle", "Sitting_Talking", "Idle_Torch", "Jog_Fwd", "Sprint"]

var model: Node3D
var anim: AnimationPlayer
var look: Dictionary = {}
var label: Label3D
var watch: Node3D = null  # who to turn the head to when close
var _clip := ""
var _head: HeadLook
var _phase := 0.0   # per-person offset so a crowd never moves in step
var _pace := 1.0


## Turns the head toward the actor's `watch` node, on top of whatever clip is playing.
class HeadLook extends SkeletonModifier3D:
	const RANGE := 4.5
	var actor: Actor3D
	var yaw := 0.0

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null or actor == null:
			return
		var i := sk.find_bone("head")
		if i < 0:
			return
		var pose := sk.get_bone_global_pose(i)
		var goal := 0.0
		var target := actor.watch
		if target != null and is_instance_valid(target) and target.is_inside_tree():
			var local: Vector3 = sk.global_transform.affine_inverse() * (target.global_position + Vector3(0, 1.5, 0))
			var d := local - pose.origin
			var want := atan2(d.x, d.z)
			if actor.global_position.distance_to(target.global_position) < RANGE and absf(want) < 1.9:
				goal = clampf(want, -0.95, 0.95)
		yaw = lerpf(yaw, goal, 0.08)
		if absf(yaw) < 0.005:
			return
		pose.basis = Basis(Vector3.UP, yaw) * pose.basis
		sk.set_bone_global_pose(i, pose)


func setup(p_look: Dictionary, display_name: String = "") -> void:
	look = p_look
	var id := str(look.get("cast", FALLBACK))
	var path := CAST_DIR % id
	if not ResourceLoader.exists(path):
		path = CAST_DIR % FALLBACK
	model = (load(path) as PackedScene).instantiate()
	add_child(model)
	var height := float(look.get("height", 1.0))
	var sk := model.get_node(SKELETON_PATH) as Skeleton3D
	var head_y: float = sk.get_bone_global_rest(sk.find_bone("head")).origin.y
	var target_y := BUST_HEAD_Y if bool(look.get("bust", false)) else BASE_HEIGHT * HEAD_RATIO * height
	model.scale = Vector3.ONE * (target_y / maxf(head_y, 0.1))
	_head = HeadLook.new()
	_head.actor = self
	sk.add_child(_head)
	var h := absi(hash(id))
	_phase = float(h % 97) / 97.0
	_pace = 0.9 + float(h % 21) / 100.0
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for n: String in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(_on_finished)
	play("Idle")
	if display_name != "":
		label = Label3D.new()
		label.text = display_name
		label.font = FONT
		label.font_size = 28
		label.fixed_size = true  # V14.3: same readable screen size near and far (distance limit in realm3d)
		label.pixel_size = 0.0011
		label.outline_size = 10
		label.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
		label.modulate = Color("fff0c8")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = false   # world occludes far labels; no screen clutter
		label.position = Vector3(0, BASE_HEIGHT * height + 0.42, 0)
		add_child(label)


func play(clip: String) -> void:
	if clip == _clip or anim == null or not anim.has_animation(clip):
		return
	_clip = clip
	var idle := clip.begins_with("Idle")
	anim.play(clip, 0.25, _pace if idle else 1.0)
	if idle:
		anim.seek(anim.get_animation(clip).length * _phase)


## The blow of a broken lie: a flinch, then back to what they were doing.
func react() -> void:
	if anim == null or not anim.has_animation("Hit_Head"):
		return
	_clip = "Hit_Head"
	anim.play("Hit_Head", 0.1, 0.8)


func _on_finished(clip: StringName) -> void:
	if str(clip) == "Hit_Head":
		_clip = ""
		play("Idle")


var _carry: Node3D = null

## A carried parcel (crate/jar) while the NPC hauls goods between spots.
func set_carry(on: bool, col: Color = Color("a8643a")) -> void:
	if on and _carry == null:
		_carry = Node3D.new()
		add_child(_carry)
		Builder3D.box(_carry, Vector3(0.34, 0.26, 0.3), Vector3(0, 1.02, 0.34) * float(look.get("height", 1.0)), col)
	elif not on and _carry != null:
		_carry.queue_free()
		_carry = null


func face_to(target: Vector3) -> void:
	var d := target - global_position
	if d.length() > 0.1:
		rotation.y = atan2(d.x, d.z)
