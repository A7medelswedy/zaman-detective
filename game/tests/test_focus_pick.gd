extends GutTest
## Regression: "I walk up to one NPC and another one answers". E talks to Realm3D.nearest, which
## pick_focus chooses; it must follow the NPC node's live position, prefer who is in front of the
## camera, and not flip between two close NPCs on a tiny distance change.


func _pt(id: String, x: float, z: float, node: Node3D = null) -> Dictionary:
	return {"kind": "npc", "id": id, "name": id, "pos": Vector3(x, 0, z), "node": node}


func test_follows_the_live_node_not_the_spawn_pos() -> void:
	var walker := Node3D.new()
	walker.position = Vector3(1.0, 0, 0)  # spawned far away (pos), walked up to the player
	var pts := [_pt("far_spawn", 30, 30, walker), _pt("other", 2.2, 0)]
	var got := Realm3D.pick_focus(pts, Vector2.ZERO, Vector2.ZERO, {})
	assert_eq(got.get("id"), "far_spawn")
	walker.free()


func test_prefers_the_npc_in_front_of_the_camera() -> void:
	var pts := [_pt("behind", 0, -1.4), _pt("ahead", 0, 1.8)]
	var got := Realm3D.pick_focus(pts, Vector2.ZERO, Vector2(0, 1), {})
	assert_eq(got.get("id"), "ahead", "the one the player looks at wins over a slightly closer one behind")


func test_current_focus_sticks_unless_clearly_beaten() -> void:
	var pts := [_pt("a", 0, 1.5), _pt("b", 0.1, 1.45)]
	var cur := Realm3D.pick_focus(pts, Vector2.ZERO, Vector2(0, 1), {"kind": "npc", "id": "a"})
	assert_eq(cur.get("id"), "a", "a few cm closer is not enough to steal the prompt")
	pts = [_pt("a", 0, 2.6), _pt("b", 0, 0.8)]
	cur = Realm3D.pick_focus(pts, Vector2.ZERO, Vector2(0, 1), {"kind": "npc", "id": "a"})
	assert_eq(cur.get("id"), "b")


func test_out_of_reach_is_nobody() -> void:
	var got := Realm3D.pick_focus([_pt("x", 0, 9)], Vector2.ZERO, Vector2(0, 1), {"kind": "npc", "id": "x"})
	assert_true(got.is_empty())
