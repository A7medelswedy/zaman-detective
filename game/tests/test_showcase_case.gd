extends GutTest
## V3.3: the Pharaonic case is the full showcase: 7 npcs, 14 clues, red herrings,
## an offline bank line for every npc, and it is still solvable end to end offline.


func _era() -> Dictionary:
	return CaseEngine.load_era_file("res://data/eras/pharaonic.json")


func test_size_and_red_herrings() -> void:
	var c: Dictionary = _era()["case"]
	assert_between(c["npcs"].size(), 6, 8)
	assert_gte(c["clues"].size(), 12)
	var rh := 0
	for cl: Dictionary in c["clues"]:
		if cl.get("red_herring", false):
			rh += 1
	assert_gte(rh, 2)
	assert_gte(c["trial"]["loopholes"].size(), 3)


func test_every_npc_is_scheduled_and_has_bank_lines() -> void:
	var d := _era()
	var bank := OfflineBank.load_for_era("pharaonic")
	for n: Dictionary in d["case"]["npcs"]:
		var id: String = n["id"]
		assert_true(d["map"]["schedule"].has(id), "schedule " + id)
		for key in ["greet", "smalltalk", "threaten", "modern_word", "unknown"]:
			assert_gt(bank.data["npcs"][id].get(key, []).size(), 0, "%s.%s" % [id, key])
		for other: Dictionary in d["case"]["npcs"]:
			assert_true(bank.data["npcs"][id].has("ask_about_" + str(other["id"])), "%s about %s" % [id, other["id"]])
		assert_true(bank.data["exhausted"].has(id))


func test_new_npc_intent_is_recognised() -> void:
	var bank := OfflineBank.load_for_era("pharaonic")
	assert_eq(bank.matcher.classify("تعرف ايه عن خنتي")["intent"], "ask_about_khenti")
	assert_eq(bank.matcher.classify("مين الوكيل ده")["intent"], "ask_about_ptahmose")


func test_second_route_breaks_the_lie_via_the_priest() -> void:
	GameState.load_era("pharaonic")
	var e := GameState.engine
	e.examine("o_lamps")
	assert_true(Confront.attempt(e, "l_khenti_all_lit", "c_lamp_oil"))
	assert_eq(e.ask_for_clue("khenti", "c_khenti_rota"), "c_khenti_rota")
	assert_true(Confront.attempt(e, "l_neferet_in_temple", "c_khenti_rota"))


# ---- V3.4: the Prehistoric case is a showcase too (tribal council, oath / ordeal rules)
func _pre() -> Dictionary:
	return CaseEngine.load_era_file("res://data/eras/prehistoric.json")


func test_prehistoric_size_and_loopholes() -> void:
	var c: Dictionary = _pre()["case"]
	assert_between(c["npcs"].size(), 6, 8)
	assert_gte(c["clues"].size(), 12)
	assert_gte(c["trial"]["loopholes"].size(), 3)
	var rh := 0
	for cl: Dictionary in c["clues"]:
		if cl.get("red_herring", false):
			rh += 1
	assert_gte(rh, 2)


func test_prehistoric_npcs_scheduled_and_in_bank() -> void:
	var d := _pre()
	var bank := OfflineBank.load_for_era("prehistoric")
	for n: Dictionary in d["case"]["npcs"]:
		var id: String = n["id"]
		assert_true(d["map"]["schedule"].has(id), "schedule " + id)
		for key in ["greet", "smalltalk", "threaten", "modern_word", "unknown"]:
			assert_gt(bank.data["npcs"][id].get(key, []).size(), 0, "%s.%s" % [id, key])
		for other: Dictionary in d["case"]["npcs"]:
			assert_true(bank.data["npcs"][id].has("ask_about_" + str(other["id"])), "%s about %s" % [id, other["id"]])
		assert_true(bank.data["exhausted"].has(id))


func test_prehistoric_second_route_via_stranger() -> void:
	GameState.load_era("prehistoric")
	var e := GameState.engine
	e.examine("o_flint")
	assert_true(Confront.attempt(e, "l_ramo_workshop", "c_flint_chips"))
	assert_eq(e.ask_for_clue("gaba", "c_gaba_testimony"), "c_gaba_testimony")
	assert_true(CourtEngine.from_case(e.case_data, e.owned_clues).has_trial())
