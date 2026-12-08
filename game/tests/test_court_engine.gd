extends GutTest
## V3.2: deterministic trial engine.

const ALL: Array = ["c_dice", "c_lamp_oil", "c_bata_testimony", "c_steward_seal"]


func _court(owned: Array = ALL) -> CourtEngine:
	var d := CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	var c := CourtEngine.from_case(d["case"], owned)
	c.open_session()
	return c


func test_conventional_path_convicts() -> void:
	var c := _court()
	assert_true(c.present("c_lamp_oil")["admitted"])
	var r := c.present("c_bata_testimony")
	assert_false(r["admitted"], "unsworn testimony is rejected")
	c.swear("bata")
	assert_true(c.present("c_bata_testimony")["admitted"])
	assert_eq(c.verdict()["outcome"], "convicted")
	assert_eq(c.verdict()["path"], "conventional")


func test_missing_element_is_insufficient() -> void:
	var c := _court()
	c.present("c_lamp_oil")
	var v := c.verdict()
	assert_eq(v["outcome"], "insufficient")
	assert_eq(v["missing"], ["e_at_scene"])


func test_inadmissible_evidence_never_counts() -> void:
	var c := _court()
	var r := c.present("c_steward_seal")
	assert_true(r["ok"])
	assert_false(r["admitted"])
	assert_ne(r["reason"], "")
	assert_false("c_steward_seal" in c.presented)


func test_cannot_present_unowned_clue() -> void:
	var c := _court(["c_dice"])
	assert_false(c.present("c_lamp_oil")["ok"])


func test_procedure_order_enforced() -> void:
	var c := _court()
	var r := c.argue_loophole("l_unsworn_complaint")  # needs the evidence step first
	assert_false(r["ok"])
	c.present("c_dice")
	assert_true(c.argue_loophole("l_unsworn_complaint")["valid"])


func test_loophole_needs_its_clue() -> void:
	var c := _court(["c_lamp_oil"])
	c.present("c_lamp_oil")
	var r := c.argue_loophole("l_unsworn_complaint")
	assert_true(r["ok"])
	assert_false(r["valid"])
	assert_eq(c.verdict()["outcome"], "insufficient")


func test_loophole_dismisses() -> void:
	var c := _court()
	c.present("c_steward_seal")
	assert_true(c.argue_loophole("l_sacred_jurisdiction")["valid"])
	assert_eq(c.verdict()["outcome"], "dismissed")
	assert_eq(c.verdict()["path"], "loophole")


func test_every_era_has_a_trial() -> void:
	for era in ["prehistoric", "pharaonic"]:
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		assert_true(CourtEngine.from_case(d["case"], []).has_trial(), era)


# ---- V3.8: cross-examination, objections, defense role, coerced/forged ----

const FAT_ALL: Array = ["c_original_deed", "c_ledger_gap", "c_ayyub_admit", "c_hasan_testimony", "c_ink_modern", "c_umm_hamdan_testimony"]


func _defense(owned: Array = FAT_ALL, coerced: Array = [], forged: Array = []) -> CourtEngine:
	var d := CaseEngine.load_era_file("res://data/eras/fatimid.json")
	var c := CourtEngine.from_case(d["case"], owned, "defense_trial", coerced, forged)
	c.open_session()
	return c


func test_statements_are_numbered_and_press_is_free() -> void:
	var c := _court()
	assert_eq(c.statements().size(), 2)
	var r := c.press("s1_alibi")
	assert_true(r["ok"])
	assert_ne(r["text_ar"], "")
	assert_eq(c.strikes, 0)


func test_breaking_statements_proves_elements() -> void:
	var c := _court()
	assert_true(c.contradict("s1_alibi", "c_lamp_oil")["broken"])
	c.swear("bata")
	assert_true(c.contradict("s2_tent", "c_bata_testimony")["broken"])
	assert_eq(c.verdict()["outcome"], "convicted")


func test_wrong_contradiction_costs_strikes_then_loses() -> void:
	var c := _court()
	for i in 3:
		var r := c.contradict("s1_alibi", "c_dice")
		assert_false(r["broken"])
	assert_eq(c.strikes, 3)
	c.present("c_lamp_oil")
	assert_eq(c.verdict()["path"], "strikes")
	assert_eq(c.verdict()["outcome"], "insufficient")


func test_unsworn_testimony_cannot_break_statement() -> void:
	var c := _court()
	var r := c.contradict("s2_tent", "c_bata_testimony")
	assert_false(r["broken"])
	assert_eq(c.strikes, 1)


func test_defense_wins_by_objection_and_contradiction() -> void:
	var c := _defense()
	assert_true(c.is_defense())
	assert_eq(c.verdict()["outcome"], "convicted", "an unopposed prosecution wins")
	assert_true(c.object_to("pe_spice_seal")["sustained"])
	assert_true(c.object_to("pe_coins")["sustained"])
	assert_true(c.contradict("s1_inherited", "c_original_deed")["broken"])
	assert_true(c.contradict("s2_her_scribe", "c_ayyub_admit")["broken"])
	assert_eq(c.verdict()["outcome"], "convicted", "s3 still stands")
	assert_true(c.contradict("s3_ayyub_saw", "c_ink_modern")["broken"])
	assert_eq(c.verdict()["outcome"], "acquitted")


func test_defense_overruled_objection_strikes() -> void:
	var c := _defense()
	var r := c.object_to("pe_copy_hearsay")
	assert_false(r["sustained"])
	assert_eq(c.strikes, 1)


func test_defense_loses_on_strikes() -> void:
	var c := _defense()
	for i in 3:
		c.object_to("pe_copy_hearsay")
	assert_eq(c.verdict()["outcome"], "convicted")
	assert_eq(c.verdict()["path"], "strikes")


func test_defense_loophole_dismisses() -> void:
	var c := _defense()
	c.present("c_original_deed")
	assert_true(c.argue_loophole("l_interested_witness")["valid"])
	assert_eq(c.verdict()["outcome"], "dismissed")


func test_forged_clue_is_inadmissible() -> void:
	var c := _court(ALL)
	c.forged_detected.append("c_lamp_oil")
	var r := c.present("c_lamp_oil")
	assert_false(r["admitted"])


func test_coerced_testimony_needs_corroboration() -> void:
	var d := CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	var c := CourtEngine.from_case(d["case"], ALL, "trial", ["bata"])
	c.open_session()
	c.swear("bata")
	assert_false(c.present("c_bata_testimony")["admitted"], "coerced and alone")
	assert_true(c.present("c_lamp_oil")["admitted"])
	assert_true(c.present("c_bata_testimony")["admitted"], "corroborated now")


func test_fatimid_has_defense_trial() -> void:
	var d := CaseEngine.load_era_file("res://data/eras/fatimid.json")
	assert_true(d["case"].has("defense_trial"))


func test_court_screen_opens_both_trials() -> void:
	GameState.load_era("fatimid")
	var e := GameState.engine
	var s := CourtScreen.new()
	add_child_autofree(s)
	assert_true(s.open_for(e, ItemEngine.new()))
	assert_false(s.court.is_defense())
	s._on_switch()
	assert_true(s.court.is_defense())
	assert_gt(s._exhibit_ids.size(), 0)
