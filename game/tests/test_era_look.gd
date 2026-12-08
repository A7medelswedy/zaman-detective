extends GutTest
## V12.3: each era has its own look, and the quality levels degrade cleanly.


func _make(era: String) -> EraLook:
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	var look := EraLook.new()
	add_child_autofree(look)
	look.setup(era, Environment.new(), sun)
	look.populate({"a": Vector3.ZERO}, func(_x: float, _z: float) -> float: return 0.0, [])
	look.apply_time(10.0, 80.0, Color.WHITE, 1.0, 0.3, Color.BLUE, Color.ORANGE, Color.GRAY, 0.5)
	return look


func test_each_era_has_a_distinct_grade_and_fog() -> void:
	var fogs := {}
	var grades := {}
	for era: String in ["prehistoric", "pharaonic", "fatimid"]:
		var l := _make(era)
		fogs[l.env.fog_light_color.to_html()] = true
		grades[str(l.env.adjustment_color_correction.gradient.colors)] = true
	assert_eq(fogs.size(), 3)
	assert_eq(grades.size(), 3)


func test_quality_levels_degrade_cleanly() -> void:
	var l := _make("fatimid")
	assert_true(l.env.ssao_enabled and l.env.glow_enabled and l.sun.shadow_enabled)
	l.set_level(EraLook.WEB)
	assert_false(l.env.ssao_enabled or l.env.glow_enabled, "both are off in the default level")
	assert_true(l.sun.shadow_enabled)
	l.set_level(EraLook.LOW)
	assert_false(l.env.ssao_enabled or l.env.glow_enabled or l.sun.shadow_enabled)
	assert_true(l.env.adjustment_enabled, "the era grade stays on in low quality")
	l.set_level(EraLook.HIGH)
	assert_true(l.env.ssao_enabled and l.sun.shadow_enabled)
