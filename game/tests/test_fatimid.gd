extends GutTest
## V3.5: Fatimid showcase era: data, offline bank coverage, solvable with no backend.


func _bank() -> OfflineBank:
	GameState.load_era("fatimid")
	GameState.online = true
	GameState.offline_mode = false
	return OfflineBank.load_for_era("fatimid")


func test_era_loads_with_five_locations_and_six_npcs() -> void:
	_bank()
	var d: Dictionary = CaseEngine.load_era_file("res://data/eras/fatimid.json")
	assert_eq(d["map"]["locations"].size(), 5)
	assert_eq(d["case"]["npcs"].size(), 6)
	assert_true(d["case"]["showcase"])
	assert_true(ResourceLoader.exists("res://scenes/eras/fatimid.tscn"))


func test_bank_covers_every_npc() -> void:
	var bank := _bank()
	var router := AIRouter.new(bank)
	for npc: String in ["tariq", "umm_hamdan", "ayyub", "hasan", "qadi_ibrahim", "nassim"]:
		var r: Dictionary = await router.talk(npc, "السلام عليكم")
		assert_ne(str(r.get("say", "")), "", npc)


func test_case_solvable_offline() -> void:
	var bank := _bank()
	var router := AIRouter.new(bank)
	var e := GameState.engine
	e.examine("o_ink_vial")
	await router.talk("ayyub", "كنت فين وقت كتابة الصك")
	assert_true(Confront.attempt(e, "l_ayyub_innocent", "c_ink_modern"))
	var res := Accuse.attempt(e, "ayyub", "الحصول على عمولة من طارق مقابل تزوير الصك")
	assert_true(res["correct"])
