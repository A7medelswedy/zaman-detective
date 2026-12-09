extends GutTest
## V24: every court has a judge the player walks to: an NPC of the era, never the accused, with an
## opening line. Talking to that NPC (and only that NPC) offers the court in the dialogue panel.

const ERAS := ["prehistoric", "pharaonic", "fatimid"]


func _cases(d: Dictionary) -> Array:
	var out: Array = [d["case"]]
	out.append_array(d.get("extra_cases", d.get("cases", [])))
	return out


func test_every_trial_has_a_judge_who_is_not_the_accused() -> void:
	for era in ERAS:
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		var npcs := {}
		for c: Dictionary in _cases(d):
			for n: Dictionary in c.get("npcs", []):
				npcs[str(n["id"])] = true
		for c: Dictionary in _cases(d):
			for k in ["trial", "defense_trial"]:
				if not c.has(k):
					continue
				var j: Dictionary = c[k].get("judge", {})
				var where := "%s/%s/%s" % [era, c.get("id", ""), k]
				assert_false(j.is_empty(), where + " has a judge")
				assert_true(npcs.has(str(j.get("npc", ""))), where + " judge is an NPC of the era")
				assert_ne(str(j.get("npc", "")), str(c[k].get("charge", {}).get("accused_id", "")), where + " judge is not the accused")
				assert_ne(str(j.get("ask_ar", "")), "", where + " judge has an opening line")


func test_main_case_judges_fit_the_era() -> void:
	var want := {"prehistoric": "kabo", "pharaonic": "khenti", "fatimid": "qadi_ibrahim"}
	for era in ERAS:
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		assert_eq(str(CourtEngine.judge_of(d["case"]).get("npc", "")), want[era], era)
		assert_true(CourtEngine.is_judge(d["case"], want[era]), era)
		assert_false(CourtEngine.is_judge(d["case"], str(d["case"]["trial"]["charge"]["accused_id"])), era)
		assert_false(CourtEngine.is_judge(d["case"], ""), era)


func test_dialogue_offers_the_court_only_to_the_judge() -> void:
	var d := CaseEngine.load_era_file("res://data/eras/fatimid.json")
	var saved: CaseEngine = GameState.engine
	var e := CaseEngine.new()
	e.case_data = d["case"]
	GameState.engine = e
	var panel := DialoguePanel.new()
	add_child_autofree(panel)
	panel.open_for("qadi_ibrahim", "القاضي")
	assert_true(panel.court_btn.visible, "the qadi offers the court")
	panel.open_for("ayyub", "أيوب")
	assert_false(panel.court_btn.visible, "the accused does not")
	GameState.engine = saved
