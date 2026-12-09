extends GutTest
## V14.1: the automatic graphics level.

const TMP := "user://test_quality.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(TMP)


func _new() -> QualityAuto:
	var q := QualityAuto.new()
	q.path = TMP
	return q


func _run(q: QualityAuto, fps: float, seconds: float) -> void:
	for i in int(fps * seconds):
		q.tick(1.0 / fps)


func test_fast_machine_stays_balanced_and_is_remembered() -> void:
	var q := _new()
	_run(q, 60.0, 6.0)
	assert_eq(q.level, EraLook.WEB)
	var again := _new()
	again.load_saved()
	assert_true(again.benchmarked)
	assert_eq(again.level, EraLook.WEB)


func test_slow_machine_drops_to_low() -> void:
	var q := _new()
	_run(q, 30.0, 4.5)
	assert_eq(q.level, EraLook.WEB, "warm-up plus less than 3 slow seconds is not enough")
	_run(q, 30.0, 1.0)
	assert_eq(q.level, EraLook.LOW)
	assert_false(q.wants_2d)


func test_still_slow_in_low_asks_for_2d_once() -> void:
	var q := _new()
	_run(q, 30.0, 6.0)
	_run(q, 30.0, 6.0)
	assert_true(q.wants_2d)
	assert_false(q.tick(1.0), "asked only once")
	var again := _new()
	again.load_saved()
	assert_false(again.wants_2d, "the fallback is not remembered")
	assert_eq(again.level, EraLook.LOW)


func test_a_single_hiccup_does_not_degrade() -> void:
	var q := _new()
	_run(q, 60.0, 6.0)
	q.tick(1.5)
	_run(q, 60.0, 6.0)
	assert_eq(q.level, EraLook.WEB)


func test_web_is_light_unless_the_url_asks_for_3d() -> void:
	assert_true(Realm3D.wants_3d(true, "", false, false), "V24: the browser is 3D by default")
	assert_true(Realm3D.wants_3d(true, "2d", false, false), "V24: no 2D for players, ?mode=2d is ignored")
	assert_true(Realm3D.wants_3d(true, "3d", false, false))
	assert_false(Realm3D.wants_3d(true, "3d", true, false), "Web2D ships no 3D assets")
	assert_true(Realm3D.wants_3d(false, "", false, false))
	assert_false(Realm3D.wants_3d(false, "", false, true))


func test_fallback_brings_back_the_2d_scene() -> void:
	var era: Node = load("res://scenes/eras/pharaonic.tscn").instantiate()
	era.era_id = "pharaonic"
	add_child_autofree(era)
	era.w3d = Realm3D.new()
	era.add_child(era.w3d)
	era.tile_layer.visible = false
	era.world.visible = false
	era._fall_back_to_2d()
	assert_null(era.w3d)
	assert_true(era.illustrated or era.world.visible, "something 2D is on screen")
	assert_true(Realm3D.fell_back)
	Realm3D.fell_back = false


func test_player_choice_is_never_overridden() -> void:
	var q := _new()
	assert_eq(q.cycle(EraLook.HIGH), EraLook.LOW)
	assert_eq(q.cycle(EraLook.HIGH), EraLook.HIGH)
	_run(q, 20.0, 12.0)
	assert_eq(q.level, EraLook.HIGH)


func test_far_culling_spares_large_meshes() -> void:
	assert_eq(Realm3D.cull_distance(0.4), 35.0)
	assert_eq(Realm3D.cull_distance(8.0), 0.0)
