extends GutTest


func test_senet_always_terminates_and_legal() -> void:
	for seed_value in range(1, 30):
		var s := MiniGames.Senet.new(seed_value)
		var guard := 0
		while s.winner() < 0 and guard < 500:
			s.throw()
			var side := s.turn
			var c := s.npc_choice() if side == 1 else (s.legal_moves(0)[0] if not s.legal_moves(0).is_empty() else -1)
			if c >= 0:
				s.play(side, c)
			else:
				s.pass_turn()
			guard += 1
		assert_true(s.winner() >= 0, "senet ended for seed %d" % seed_value)


func test_senet_capture() -> void:
	var s := MiniGames.Senet.new(1)
	s.pawns = [[3, 0], [5, 0]]
	s.roll = 2
	assert_true(s.move(0, 0))
	assert_eq(s.pawns[1][0], 3)


func test_knucklebones_scoring_and_removal() -> void:
	var b := MiniGames.Knucklebones.new(1)
	b.grids[0][0] = [4, 4]
	assert_eq(b.column_score(0, 0), 16)
	b.grids[1][0] = [4]
	b.roll = 4
	b.place(0, 0)
	assert_eq(b.grids[1][0].size(), 0)
	assert_eq(b.column_score(0, 0), 36)


func test_knucklebones_finishes() -> void:
	for seed_value in range(1, 20):
		var b := MiniGames.Knucklebones.new(seed_value)
		var guard := 0
		while not b.is_over() and guard < 100:
			b.throw()
			var side := b.turn
			var col := b.npc_choice() if side == 1 else _first_open(b)
			if col < 0 or not b.place(side, col):
				b.turn = 1 - side
			guard += 1
		assert_true(b.is_over())
		assert_true(b.winner() >= 0)


func _first_open(b: MiniGames.Knucklebones) -> int:
	for c in 3:
		if b.can_place(0, c):
			return c
	return -1


func test_deben_all_puzzles_solvable() -> void:
	for lvl in 3:
		var p := MiniGames.deben_puzzle(lvl)
		var sol := MiniGames.deben_solve(p)
		assert_false(sol.is_empty())
		assert_true(MiniGames.deben_check(p, sol))
	assert_false(MiniGames.deben_check(MiniGames.deben_puzzle(0), [0]))
	assert_false(MiniGames.deben_check(MiniGames.deben_puzzle(0), [0, 0]))


func test_papyrus() -> void:
	assert_true(MiniGames.papyrus_check(["a", "b", "c"]))
	assert_false(MiniGames.papyrus_check(["c", "b", "a"]))
	assert_false(MiniGames.papyrus_check(["a", "b"]))


func test_reward_once_and_save() -> void:
	var eng := CaseEngine.new()
	eng.load_era(CaseEngine.load_era_file("res://data/eras/pharaonic.json"))
	var items := ItemEngine.for_era("pharaonic")
	var m := MiniGames.new()
	var before := int(eng.trust.get("hori", 0))
	var r := m.finish("senet", false, eng, items)
	assert_eq(r["trust"], 0)
	r = m.finish("senet", true, eng, items)
	assert_eq(int(eng.trust["hori"]), before + 2)
	m.finish("senet", true, eng, items)
	assert_eq(int(eng.trust["hori"]), before + 2, "reward paid once")
	var m2 := MiniGames.new()
	m2.from_dict(m.to_dict())
	assert_eq(m2.played["senet"], "won")


func test_games_reference_real_npcs() -> void:
	for id: String in MiniGames.GAMES:
		var g: Dictionary = MiniGames.GAMES[id]
		var eng := CaseEngine.new()
		eng.load_era(CaseEngine.load_era_file("res://data/eras/%s.json" % g["era"]))
		assert_true(eng.trust.has(g["npc"]), "%s npc exists" % id)
