extends GutTest
## Every person has their own 3D model with the clips the world and dialogue use.

const CLIPS := ["Idle", "Idle_Talking", "Walk", "Sprint", "Interact", "Sitting_Idle", "Hit_Head"]


func test_every_look_has_its_own_model() -> void:
	var seen := {}
	for id: String in Looks3D.LOOKS:
		var cast := str(Looks3D.LOOKS[id].get("cast", ""))
		assert_eq(cast, id, "%s uses its own model" % id)
		assert_true(ResourceLoader.exists(Actor3D.CAST_DIR % cast), "model exists: %s" % id)
		seen[cast] = true
	assert_eq(seen.size(), Looks3D.LOOKS.size())


func test_actors_load_with_clips_and_head() -> void:
	for id: String in Looks3D.LOOKS:
		var a := Actor3D.new()
		a.setup(Looks3D.LOOKS[id], id)
		add_child_autofree(a)
		var sk := a.model.get_node(Actor3D.SKELETON_PATH) as Skeleton3D
		assert_gt(sk.find_bone("head"), -1, "%s head bone" % id)
		for clip: String in CLIPS:
			assert_true(a.anim.has_animation(clip), "%s has %s" % [id, clip])


func test_react_returns_to_idle() -> void:
	var a := Actor3D.new()
	a.setup(Looks3D.LOOKS["neferet"], "")
	add_child_autofree(a)
	a.react()
	assert_eq(a.anim.assigned_animation, "Hit_Head")
	a.anim.animation_finished.emit(&"Hit_Head")
	assert_eq(a.anim.assigned_animation, "Idle")


func test_unknown_id_still_shows_a_person() -> void:
	var a := Actor3D.new()
	a.setup({}, "")
	add_child_autofree(a)
	assert_not_null(a.model)
