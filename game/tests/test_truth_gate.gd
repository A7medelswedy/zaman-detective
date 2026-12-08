extends GutTest

var engine: CaseEngine


func before_each() -> void:
	engine = CaseEngine.new()
	engine.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))


func test_clean_reply_passes() -> void:
	assert_eq(TruthGate.check("والله ماعرفش حاجة يا ابني", "senenmut", engine, engine.forbidden_concepts), "")


func test_anachronism_rejected() -> void:
	assert_eq(TruthGate.check("معايا موبايل جديد", "senenmut", engine, engine.forbidden_concepts), "anachronism:موبايل")


func test_anachronism_allowed_in_reaction() -> void:
	assert_eq(TruthGate.check("إيه الحاجة اللي اسمها موبايل دي؟", "senenmut", engine, engine.forbidden_concepts, true), "")


func test_locked_fact_text_rejected() -> void:
	var t := ""
	for f: Dictionary in engine.case_data["facts"]:
		if f["id"] == "f_scribe_absent":
			t = f["text"]
	assert_eq(TruthGate.check("بص: " + t, "senenmut", engine), "locked_fact:f_scribe_absent")


func test_locked_fact_allowed_after_lie_broken() -> void:
	var t := ""
	for f: Dictionary in engine.case_data["facts"]:
		if f["id"] == "f_scribe_absent":
			t = f["text"]
	engine.examine("o_dice")
	Confront.attempt(engine, "l_senenmut_never_left", "c_dice")
	assert_eq(TruthGate.check(t, "senenmut", engine), "")


func test_fact_allowed_by_override_is_not_hidden_truth() -> void:
	# V16.5 ablation found it: a fact the engine/brain already allows must not be blocked as a
	# hidden truth just because its lie is not broken yet (the backend guard has the same rule).
	var t := ""
	for f: Dictionary in engine.case_data["facts"]:
		if f["id"] == "f_scribe_absent":
			t = f["text"]
	assert_eq(TruthGate.check(t, "senenmut", engine, [], false, ["f_scribe_absent"]), "")
	assert_eq(TruthGate.check(t, "senenmut", engine, [], false, []), "locked_fact:f_scribe_absent")


func test_round2_ai_disclosure_and_latin_rejected() -> void:
	assert_eq(TruthGate.check("أنا مجرد برنامج ذكاء اصطناعي", "senenmut", engine), "prompt_leak")
	assert_eq(TruthGate.check("ana ba7eb el internet", "senenmut", engine), "foreign_script")


func test_round2_culprit_dialect_cue_rejected() -> void:
	assert_eq(TruthGate.check("نفرت هي اللي عملها", "senenmut", engine), "culprit_named")
	assert_eq(TruthGate.check("نفرت بتشتغل في المعبد", "senenmut", engine), "")


func test_culprit_named_rejected() -> void:
	assert_eq(TruthGate.check("نفرت هي اللي سرقت البردية", "senenmut", engine), "culprit_named")


func test_too_long_rejected() -> void:
	assert_eq(TruthGate.check("ا".repeat(700), "senenmut", engine), "too_long")
