extends GutTest


func test_quest_log_progress() -> void:
	var eng := CaseEngine.new()
	eng.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	var q := QuestLog.build(eng)
	assert_eq(q.size(), 4)
	assert_false(q[3]["done"])
	eng.solved = true
	assert_true(QuestLog.build(eng)[3]["done"])
	assert_true(QuestLog.as_text(eng).contains("[x]"))
