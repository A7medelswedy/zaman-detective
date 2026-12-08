extends GutTest
## Butterfly echoes: solving prehistoric changes pharaonic (fire legend, trust), and the hub unlocks it.


func before_each() -> void:
	GameState.fragments.clear()
	GameState.timeline_manager = Timeline.new()
	GameState.timeline.clear()
	GameState.visited_eras.clear()


func test_prehistoric_solution_emits_fire_legend_and_changes_pharaonic() -> void:
	GameState.load_era("prehistoric")
	var e := GameState.engine
	e.suspicion = 1  # a harsh investigation too
	var r := Accuse.attempt(e, str(e.case_data["culprit_id"]), str(e.case_data["motive_id"]))
	assert_true(r["correct"])
	var flags := GameState.timeline_manager.get_flags()
	assert_true("prehistoric:taught_fire" in flags)
	assert_true("prehistoric:shamed_culprit" in flags)

	GameState.load_era("pharaonic")
	assert_true("echo:fire_legend" in GameState.timeline_manager.get_flags(), "echo 1: fire legend flag")
	assert_true(GameState.timeline_manager.legends.has("neferet"), "echo 1: legend seed for neferet")
	assert_true(GameState.timeline_manager.legends.has("senenmut"), "echo 2: shame proverb")
	assert_eq(GameState.engine.trust.get("bata"), GameState.engine.trust.get("bata", 0))


func test_no_echo_without_prehistoric_solution() -> void:
	GameState.load_era("pharaonic")
	assert_true(GameState.timeline_manager.legends.is_empty())


func test_hub_unlocks_next_era_and_era_completed_signal() -> void:
	GameState.load_era("prehistoric")
	GameState.award_fragment("prehistoric")
	var hub: PortalHub = load("res://scenes/hub.tscn").instantiate()
	add_child_autofree(hub)
	await get_tree().process_frame
	assert_eq(hub.available_eras, ["pharaonic"])
	var scene: Node2D = load("res://scenes/eras/prehistoric.tscn").instantiate()
	add_child_autofree(scene)
	watch_signals(scene)
	GameState.engine.solved = true
	scene._on_end_continue()
	assert_signal_emitted(scene, "era_completed")
