extends GutTest

var engine: CaseEngine
var era: Dictionary


func before_each() -> void:
	era = CaseEngine.load_era_file("res://data/eras/fatimid.json")
	engine = CaseEngine.new()
	engine.load_era(era)


func test_unresolved_when_no_accusation() -> void:
	assert_eq(LearningReport.ending_id(engine, ""), "unresolved")


func test_wrongful_for_wrong_person() -> void:
	assert_eq(LearningReport.ending_id(engine, "hasan"), "wrongful")


func test_narrow_without_evidence() -> void:
	assert_eq(LearningReport.ending_id(engine, str(engine.case_data["culprit_id"])), "narrow")


func test_justice_with_all_clues() -> void:
	for id: String in LearningReport.key_clues(engine):
		engine.owned_clues.append(id)
	assert_eq(LearningReport.ending_id(engine, str(engine.case_data["culprit_id"])), "justice")


func test_report_has_sections_and_sources() -> void:
	var t := LearningReport.build(engine, era, "")
	assert_true("تقرير التعلّم" in t)
	assert_true("المصادر" in t)
	assert_true("المقريزي" in t)
