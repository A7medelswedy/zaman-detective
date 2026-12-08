extends GutTest
## V20 badges: decided by code from the player's actions, saved, never doubled.


func _engine(broken_all: bool) -> CaseEngine:
	var e := CaseEngine.new()
	e.case_data = {"lies": [{"id": "l1"}, {"id": "l2"}]}
	if broken_all:
		e.broken_lies.assign(["l1", "l2"])
	return e


func test_clean_solve_gives_craft_badges() -> void:
	var a := Achievements.new()
	var got := a.on_solved("prehistoric", _engine(true))
	assert_has(got, "no_phone")
	assert_has(got, "sharp_eye")
	assert_has(got, "all_lies")
	assert_eq(a.on_solved("prehistoric", _engine(true)).size(), 0, "never twice")


func test_phone_and_wrong_accusation_block_badges() -> void:
	var a := Achievements.new()
	a.used_phone("pharaonic")
	a.accused_wrong("pharaonic")
	var got := a.on_solved("pharaonic", _engine(false))
	assert_does_not_have(got, "no_phone")
	assert_does_not_have(got, "sharp_eye")
	assert_does_not_have(got, "all_lies")


func test_time_walker_needs_three_clean_eras() -> void:
	var a := Achievements.new()
	for era in ["prehistoric", "pharaonic"]:
		a.on_solved(era, _engine(false))
	assert_does_not_have(a.unlocked, "time_walker")
	assert_has(a.on_solved("fatimid", _engine(false)), "time_walker")


func test_smart_asker_and_save_roundtrip() -> void:
	var sq := SmartQuestions.load_default()
	var entries: Dictionary = (sq.data["eras"] as Dictionary)["fatimid"]
	for npc: String in entries:
		sq.found["fatimid/" + npc] = true
	var a := Achievements.new()
	a.used_phone("fatimid")
	assert_has(a.on_solved("fatimid", _engine(false), sq), "smart_asker")
	var b := Achievements.new()
	b.from_dict(a.to_dict())
	assert_eq(b.unlocked, a.unlocked)
	assert_true(b.phone_eras.has("fatimid"))
	assert_eq(Achievements.lines(["sharp_eye"]).size(), 1)


func test_accuse_needs_grounds() -> void:
	var e := CaseEngine.new()
	assert_false(Accuse.has_grounds(e), "no clue and no broken lie: no accusation")
	e.owned_clues.assign(["a", "b", "c"])
	assert_true(Accuse.has_grounds(e))
	var e2 := CaseEngine.new()
	e2.broken_lies.assign(["l1"])
	assert_true(Accuse.has_grounds(e2))
