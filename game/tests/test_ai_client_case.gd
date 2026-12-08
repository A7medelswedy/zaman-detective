extends GutTest
## V11.2: the talk request carries the engine's active case id.

var _saved_engine: CaseEngine


func before_each() -> void:
	_saved_engine = GameState.engine


func after_each() -> void:
	GameState.engine = _saved_engine


func test_body_follows_the_active_case() -> void:
	var era := CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	var engine := CaseEngine.new()
	engine.load_era(era)
	GameState.engine = engine
	var board := CaseBoard.new()
	board.load_from_era(era)
	var client: AIClient = autofree(AIClient.new())
	assert_eq(str(client.build_body("hori", "x")["case_id"]), "pharaonic_main")
	board.open_case(engine, "pharaonic_tura_short")
	assert_eq(str(client.build_body("hori", "x")["case_id"]), "pharaonic_tura_short")


## V15.1: the era-start warm-up names every NPC of the active case with its allowed facts.
func test_warm_body_lists_the_case_npcs() -> void:
	var era := CaseEngine.load_era_file("res://data/eras/pharaonic.json")
	var engine := CaseEngine.new()
	engine.load_era(era)
	GameState.engine = engine
	var client: AIClient = autofree(AIClient.new())
	var body := client.build_warm_body()
	assert_eq(str(body["case_id"]), "pharaonic_main")
	assert_true((body["allowed"] as Dictionary).has("hori"))
	assert_eq((body["allowed"] as Dictionary).size(), (engine.case_data.get("npcs", []) as Array).size())
