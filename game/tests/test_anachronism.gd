extends GutTest
## T2.3: modern words get a deterministic anachronism reaction in every playable era.


func _router(era: String) -> AIRouter:
	GameState.load_era(era)
	GameState.online = true
	GameState.offline_mode = false
	return AIRouter.new(OfflineBank.load_for_era(era))


func test_modern_words_react_in_each_era() -> void:
	for era: String in ["prehistoric", "pharaonic"]:
		var r := _router(era)
		var npc: String = str(GameState.engine.case_data["npcs"][0]["id"])
		var calls_remote := [false]
		r.remote = func(_n: String, _t: String) -> Dictionary:
			calls_remote[0] = true
			return {}
		var res: Dictionary = await r.talk(npc, "معاك موبايل؟")
		assert_true(res.get("anachronism", false), "%s: flagged" % era)
		assert_ne(str(res["say"]), "")
		assert_false(calls_remote[0], "%s: no LLM call needed" % era)


func test_offline_toggle_forces_bank() -> void:
	var r := _router("pharaonic")
	GameState.offline_mode = true
	assert_false(r.is_online())
	GameState.offline_mode = false
