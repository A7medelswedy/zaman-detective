extends GutTest
## V3.7: deterministic item engine + 2-paths rule on the compiled data.

const ERAS := ["prehistoric", "pharaonic", "fatimid"]


func _eng(era: String = "pharaonic") -> ItemEngine:
	return ItemEngine.for_era(era)


func test_collect_helpers_match_sources() -> void:
	for era in ERAS:
		var e := _eng(era)
		for id: String in e.catalog:
			for s: Dictionary in e.sources_of(id, "hidden"):
				assert_has(e.ids_at("hidden", s["where"]), id)
			for s: Dictionary in e.sources_of(id, "npc"):
				assert_has(e.ids_at("npc", s["where"]), id)
		# a gift appears only once trust is high enough, and only once
		for id: String in e.catalog:
			for s: Dictionary in e.sources_of(id, "npc"):
				var t := int(s.get("min_trust", 0))
				var e2 := _eng(era)
				if t > 0:
					assert_false(e2.collect_gifts(s["where"], t - 1).has(id))
				assert_has(e2.collect_gifts(s["where"], t), id)
				assert_false(e2.collect_gifts(s["where"], t).has(id))


func test_catalogs_load() -> void:
	for era in ERAS:
		assert_gt(_eng(era).catalog.size(), 8, era)
	assert_true(_eng().catalog.has("tool_ring_truth"))


func test_two_paths_rule_every_required_object_clue_has_item_route() -> void:
	for era in ERAS:
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		var e := _eng(era)
		var routed := {}
		for id: String in e.catalog:
			if e.clue_of(id) != "" and e.item(id).get("admissibility", "legit") != "forged":
				routed[e.clue_of(id)] = true
		var obj_clues := {}
		for c: Dictionary in d["case"]["clues"]:
			if c["source"] == "object" and not c.get("red_herring", false):  # same rule as the validator
				obj_clues[c["id"]] = true
		for st: Dictionary in d["case"]["solution_path"]:
			var cl: String = st.get("clue", "")
			if cl != "" and obj_clues.has(cl):
				assert_true(routed.has(cl), "%s: %s has an item route" % [era, cl])


func test_npc_gives_item_only_with_enough_trust() -> void:
	var e := _eng()
	assert_false(e.receive_from_npc("it_ink_dice", "bata", 0)["ok"])
	assert_eq(e.receive_from_npc("it_ink_dice", "bata", 0)["reason"], "trust")
	assert_true(e.receive_from_npc("it_ink_dice", "bata", 1)["ok"])
	assert_true(e.has_item("it_ink_dice"))
	assert_false(e.receive_from_npc("it_ink_dice", "bata", 5)["ok"], "no duplicates")
	assert_eq(e.receive_from_npc("it_ink_dice", "hori", 9)["reason"], "no_source")


func test_barter_buy_and_sell() -> void:
	var e := _eng()
	e.coins = 2
	assert_eq(e.buy("it_ink_dice", "hori")["reason"], "coins")
	e.coins = 10
	assert_true(e.buy("it_ink_dice", "hori")["ok"])
	assert_eq(e.coins, 7)
	var gain := e.sell("it_ink_dice")
	assert_eq(gain, 1)
	assert_eq(e.coins, 8)
	assert_false(e.has_item("it_ink_dice"))


func test_hidden_find_needs_tool_with_limited_uses() -> void:
	var e := _eng()
	assert_eq(e.search_hidden("it_lamp_oil_jar", "o_lamps")["reason"], "tool")
	e.receive_from_npc("tool_wedjat", "khenti", 2)
	assert_eq(e.uses_left["tool_wedjat"], 3)
	assert_true(e.search_hidden("it_lamp_oil_jar", "o_lamps")["ok"])
	assert_eq(e.uses_left["tool_wedjat"], 2)
	assert_true(e.use_tool("tool_wedjat"))
	assert_true(e.use_tool("tool_wedjat"))
	assert_false(e.use_tool("tool_wedjat"), "out of uses")


func test_combine_papyrus_halves() -> void:
	var e := _eng()
	e.receive_from_npc("tool_wedjat", "khenti", 2)
	e.receive_from_npc("it_ledger_page", "bata", 2)
	assert_eq(e.combine("it_ledger_page", "it_ledger_page_b"), "", "need both halves")
	e.search_hidden("it_ledger_page_b", "o_ledger")
	assert_eq(e.combine("it_ledger_page_b", "it_ledger_page"), "it_ledger_whole")
	assert_true(e.has_item("it_ledger_whole"))


func test_ring_of_truth_marks_testimony_coerced() -> void:
	var e := _eng()
	assert_false(e.use_ring("bata"), "no ring yet")
	e.grant_quest(ItemEngine.RING)
	assert_true(e.use_ring("bata"))
	assert_false(e.testimony_admissible("bata", false), "coerced without corroboration")
	assert_true(e.testimony_admissible("bata", true), "corroborated")
	assert_true(e.testimony_admissible("meryt", false), "others unaffected")
	assert_eq(e.uses_left[ItemEngine.RING], 2)


func test_forged_item_detected_by_tool() -> void:
	var e := ItemEngine.for_era("fatimid")
	e.receive_from_npc("it_deed_copy", "ayyub", 0)
	e.receive_from_npc("it_deed_copy", "ayyub", 0)
	assert_eq(e.admissibility("it_deed_copy"), "forged_undetected")
	e.buy("tool_astrolabe", "nassim")
	e.coins = 20
	assert_true(e.buy("tool_astrolabe", "nassim")["ok"])
	assert_eq(e.examine("it_deed_copy", "tool_astrolabe")["hidden"], "forged")
	assert_eq(e.admissibility("it_deed_copy"), "forged")


func test_save_roundtrip() -> void:
	var e := _eng()
	e.grant_quest(ItemEngine.RING)
	e.use_ring("meryt")
	var e2 := _eng()
	e2.from_dict(e.to_dict())
	assert_eq(e2.inventory, e.inventory)
	assert_eq(e2.uses_left[ItemEngine.RING], 2)
	assert_eq(e2.coerced_npcs, e.coerced_npcs)
