extends GutTest
## V8.3: illustrated locations: yaml view data is complete and the scene wires hotspots correctly.


func _wm(era: String) -> WorldMap:
	return WorldMap.from_era(CaseEngine.load_era_file("res://data/eras/%s.json" % era))


func test_every_location_has_view_for_all_things() -> void:
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		var wm := _wm(era)
		for id in wm.order:
			var loc: Dictionary = wm.location(id)
			var v: Dictionary = loc.get("view", {})
			assert_false(v.is_empty(), "%s/%s has view" % [era, id])
			assert_eq(str(v.get("backdrop")), "backdrop_%s" % id)
			for npc in loc.get("npc_cells", {}):
				assert_true((v["npcs"] as Dictionary).has(npc), "%s/%s npc %s" % [era, id, npc])
			for o in loc.get("object_cells", {}):
				assert_true((v["objects"] as Dictionary).has(o), "%s/%s obj %s" % [era, id, o])
			for e: Dictionary in loc.get("exits", []):
				assert_true((v["exits"] as Dictionary).has(e["to"]), "%s/%s exit %s" % [era, id, e["to"]])


func test_missing_backdrop_means_no_illustrated_mode() -> void:
	var loc := {"view": {"backdrop": "backdrop_nowhere", "npcs": {}, "objects": {}, "exits": {}}}
	assert_false(IllustratedScene.can_show("pharaonic", loc))
	assert_false(IllustratedScene.can_show("pharaonic", {}), "no view data at all")


func test_hotspots_sorted_and_keyboard_cycle() -> void:
	var s := IllustratedScene.new()
	add_child_autofree(s)
	var view := {
		"backdrop": "backdrop_x",
		"npcs": {"bata": [0.7, 0.8]},
		"objects": {"o_dice": [0.2, 0.7]},
		"exits": {"nile_dock": [0.95, 0.6]},
	}
	var items := [
		{"kind": "npc", "id": "bata", "name": "باتا"},
		{"kind": "object", "id": "o_dice", "name": "نرد"},
		{"kind": "exit", "id": "nile_dock", "name": "رصيف النيل"},
		{"kind": "npc", "id": "ghost", "name": "بدون مكان"},  # no view entry: skipped
	]
	s.show_location("pharaonic", view, items)
	assert_eq(s.hotspots.size(), 3)
	assert_eq((s.hotspots[0] as IllustratedScene.Hotspot).target_id, "o_dice", "left to right")
	var got: Array[String] = []
	s.focus_changed.connect(func(_k: String, id: String) -> void: got.append(id))
	s.cycle(1)
	s.cycle(1)
	s.cycle(-1)
	assert_eq(got, ["o_dice", "bata", "o_dice"])
	var hit: Array[String] = []
	s.activated.connect(func(k: String, id: String) -> void: hit.append("%s:%s" % [k, id]))
	(s.hotspots[2] as IllustratedScene.Hotspot).pressed.emit()
	assert_eq(hit, ["exit:nile_dock"])
