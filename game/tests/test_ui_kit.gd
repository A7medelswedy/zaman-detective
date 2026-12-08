extends GutTest


func test_theme_has_button_states_and_opaque_panel() -> void:
	for era in ["", "prehistoric", "pharaonic", "fatimid"]:
		var t: Theme = UIKit.build_theme(era)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			assert_true(t.has_stylebox(st, "Button"), "%s/%s" % [era, st])
		var p: StyleBox = t.get_stylebox("panel", "PanelContainer")
		if p is StyleBoxFlat:
			assert_eq((p as StyleBoxFlat).bg_color.a, 1.0, "panel must be opaque")
		else:
			assert_true(p is StyleBoxTexture, "%s: panel is flat opaque or era chrome texture" % era)


func test_title_variation_uses_display_font() -> void:
	var t: Theme = UIKit.build_theme("")
	assert_not_null(t.get_font("font", "TitleLabel"))
	assert_ne(t.get_font("font", "TitleLabel"), t.default_font)


func test_eras_have_distinct_skins() -> void:
	assert_ne(UIKit.skin("pharaonic")["panel"], UIKit.skin("fatimid")["panel"])
	assert_eq(UIKit.skin("unknown")["name"], "neutral")


func test_icons_all_ids_draw_nonempty() -> void:
	for id in Icons.IDS:
		var tex: Texture2D = Icons.pixel_icon(id)
		var img: Image = tex.get_image()
		assert_eq(img.get_width(), Icons.SIZE)
		var filled := 0
		for y in Icons.SIZE:
			for x in Icons.SIZE:
				if img.get_pixel(x, y).a > 0.0:
					filled += 1
		assert_gt(filled, 40, "icon %s should have pixels" % id)
	assert_eq(Icons.get_icon("coin"), Icons.get_icon("coin"), "cached")


func test_objection_banner_builds_and_frees() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var b: Control = Juice.objection(host)
	assert_not_null(b.get_node_or_null("Band"))
	assert_eq(host.get_children().has(b), true)


func test_button_sound_hook_marks_buttons() -> void:
	UIKit.hook_button_sounds(get_tree())
	var btn := Button.new()
	add_child_autofree(btn)
	assert_true(btn.has_meta("snd"))


func test_title_label_is_rtl() -> void:
	var l: Label = UIKit.title_label("محقق الزمن")
	assert_eq(l.text_direction, Control.TEXT_DIRECTION_RTL)
	l.free()


func test_vector_icons_load() -> void:
	for id in Icons.IDS:
		assert_not_null(Icons.get_icon(id), id)
	assert_not_null(Icons.item_icon("it_flint_chip"))
	assert_not_null(Icons.item_icon("no_such_item"), "falls back to generic")
	assert_not_null(Icons.vector_icon("icon_it_ink_dice"))

func test_era_button_uses_vector_texture() -> void:
	assert_true(UIKit.button_tex("pharaonic", "normal") is StyleBoxTexture)
	assert_null(UIKit.button_tex("", "normal"))
	assert_not_null(UIKit.build_theme("fatimid"))
