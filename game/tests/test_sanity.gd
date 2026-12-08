extends GutTest

func test_sanity() -> void:
	assert_eq(1 + 1, 2, "GUT runs headless")


func test_viewport_is_pixel_perfect() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 640)
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 360)
	assert_eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0)
