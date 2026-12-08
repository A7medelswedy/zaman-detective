extends GutTest


func test_hear_once_and_unknown() -> void:
	var r := Rumors.new()
	assert_true(r.hear("r_fire_gift"))
	assert_false(r.hear("r_fire_gift"))
	assert_false(r.hear("nope"))
	assert_eq(r.board("prehistoric").size(), 1)
	assert_eq(r.board("fatimid").size(), 0)


func test_verify_needs_heard_and_once() -> void:
	var r := Rumors.new()
	assert_eq(r.verify("r_stone_curse"), "")
	r.hear("r_stone_curse")
	assert_eq(r.verify("r_stone_curse"), "false")
	assert_eq(r.verify("r_stone_curse"), "")


func test_spreading_false_rumor_lowers_trust_clamped() -> void:
	var r := Rumors.new()
	r.hear("r_temple_gold")
	r.spread("r_temple_gold")
	assert_eq(r.attitude("priests"), "محايد")
	r.spread("r_temple_gold")
	assert_eq(r.attitude("priests"), "عدائي")
	for i in 5:
		r.spread("r_temple_gold")
	assert_eq(r.trust_of("priests"), Rumors.MIN_TRUST)


func test_true_rumor_raises_trust() -> void:
	var r := Rumors.new()
	r.hear("r_dinar_light")
	r.spread("r_dinar_light")
	r.spread("r_dinar_light")
	assert_eq(r.attitude("merchants"), "ودود")


func test_roundtrip_and_data_integrity() -> void:
	var r := Rumors.new()
	r.hear("r_fire_gift")
	r.verify("r_fire_gift")
	var d := Rumors.new()
	d.from_dict(r.to_dict())
	assert_eq(d.heard.size(), 1)
	assert_eq(d.trust_of("gatherers"), 1)
	for rum in Rumors.RUMORS:
		assert_ne(Rumors.faction_name(rum["faction"]), "", rum["id"])
	assert_eq(Rumors.factions_for_era("fatimid").size(), 2)


func test_codex_sources_cover_entries() -> void:
	for e in Codex.ENTRIES:
		assert_ne(Codex.source_of(e["id"]), "", e["id"])
