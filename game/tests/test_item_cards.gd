extends GutTest


func test_card_style_is_opaque_with_rarity_glow() -> void:
	var s := InventoryPanel.card_style(Color.GOLD, true)
	assert_eq(s.bg_color.a, 1.0)
	assert_eq(s.border_color, Color.GOLD)
	assert_gt(s.shadow_size, 3)
