extends GutTest


func test_board_links_item_clue_and_lie() -> void:
	var eng := CaseEngine.new()
	eng.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	var items := ItemEngine.for_era("pharaonic")
	items.grant_quest("it_ink_dice")
	eng.owned_clues.append("c_dice")
	var m := EvidenceBoard.new().build(eng, items)
	var ids: Array = []
	for n: Dictionary in m["nodes"]:
		ids.append(n["id"])
	assert_true(ids.has("i:it_ink_dice"))
	assert_true(ids.has("c:c_dice"))
	var linked := false
	for l: Dictionary in m["links"]:
		if l["from"] == "i:it_ink_dice" and l["to"] == "c:c_dice":
			linked = true
	assert_true(linked)


func test_board_positions_roundtrip() -> void:
	var b := EvidenceBoard.new()
	b.move("c:x", Vector2(5, 7))
	var b2 := EvidenceBoard.new()
	b2.from_dict(b.to_dict())
	assert_eq(b2.positions["c:x"], Vector2(5, 7))


func test_inventory_panel_tooltip_and_toggle() -> void:
	var items := ItemEngine.for_era("pharaonic")
	items.grant_quest("it_ink_dice")
	var p := InventoryPanel.new()
	add_child_autofree(p)
	p.toggle(items)
	assert_true(p.visible)
	assert_string_contains(p.tooltip_for(items, "it_ink_dice"), "uncommon")
