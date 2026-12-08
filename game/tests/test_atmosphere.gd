extends GutTest


func test_noon_is_white_and_midnight_is_dark() -> void:
	assert_eq(Atmosphere.tint_for_time(0.5), Color(1, 1, 1))
	assert_lt(Atmosphere.tint_for_time(0.0).r, 0.5)


func test_tint_wraps() -> void:
	assert_eq(Atmosphere.tint_for_time(1.0), Atmosphere.tint_for_time(0.0))


func test_flicker_bounds() -> void:
	for i in 200:
		var f := Atmosphere.flicker(i * 0.037, 0.4)
		assert_between(f, 0.69, 1.31)


func test_set_time_changes_modulate() -> void:
	var a := Atmosphere.new()
	add_child_autofree(a)
	a.setup(Color.WHITE)
	a.set_time_of_day(0.0)
	var dark: Color = a._mod.color
	a.set_time_of_day(0.5)
	assert_gt(a._mod.color.r, dark.r)
	a.set_weather("rain")
	assert_not_null(a._weather_node)
	a.set_weather("none")
