extends GutTest


func test_title_has_animated_portal() -> void:
	var ts := TitleScreen.new()
	add_child_autofree(ts)
	assert_not_null(ts.portal)
	var t0: float = ts.portal.t
	ts.portal._process(0.5)
	assert_gt(ts.portal.t, t0)
	assert_eq(ts.portal.mouse_filter, Control.MOUSE_FILTER_IGNORE)
