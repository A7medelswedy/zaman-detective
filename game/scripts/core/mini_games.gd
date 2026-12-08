class_name MiniGames
extends RefCounted
## V3.9 optional mini-games. All rules and outcomes are deterministic code (seeded RNG);
## the LLM is not involved. Winning only gives soft rewards (NPC trust, coins, an optional
## NPC-sourced clue that the case rules already allow), so no case ever depends on them.

const GAMES: Dictionary = {
	"senet": {
		"era": "pharaonic", "npc": "hori", "name_ar": "سنت مع حوري",
		"intro_ar": "حوري بيحب السنت. العب معاه يمكن لسانه يفك.", "trust": 2, "coins": 0, "clue": "",
	},
	"knucklebones": {
		"era": "pharaonic", "npc": "bata", "name_ar": "نرد الفعلة",
		"intro_ar": "العمال بيلعبوا نرد حوالين النار. اقعد معاهم.", "trust": 2, "coins": 2, "clue": "",
	},
	"deben": {
		"era": "fatimid", "npc": "ayyub", "name_ar": "ميزان الوزن",
		"intro_ar": "أيوب عايز يتأكد إنك مش بتغش: وازن الكفتين.", "trust": 2, "coins": 3, "clue": "",
	},
	"papyrus": {
		"era": "fatimid", "npc": "qadi_ibrahim", "name_ar": "رقعة الورق",
		"intro_ar": "القاضي معاه أجزاء ورقة ممزقة. ركّبها صح.", "trust": 2, "coins": 0, "clue": "",
	},
}

var played: Dictionary = {}  # game id -> "won" | "lost" (reward paid once on first win)


static func games_for(era_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in GAMES:
		if GAMES[id]["era"] == era_id:
			out.append(id)
	return out


## Pay out the reward for a finished game. Win -> trust/coins/clue once. Loss -> nothing lost.
func finish(game_id: String, won: bool, engine: CaseEngine, items: ItemEngine) -> Dictionary:
	var g: Dictionary = GAMES.get(game_id, {})
	var res := {"won": won, "trust": 0, "coins": 0, "clue": ""}
	if g.is_empty() or played.get(game_id, "") == "won":
		return res
	if not won:
		played[game_id] = "lost"
		return res
	played[game_id] = "won"
	var npc := str(g["npc"])
	if engine != null and engine.trust.has(npc):
		engine.trust[npc] = int(engine.trust[npc]) + int(g["trust"])
		res["trust"] = int(g["trust"])
	if items != null:
		items.coins += int(g["coins"])
		res["coins"] = int(g["coins"])
	if engine != null and str(g["clue"]) != "":
		res["clue"] = engine.ask_for_clue(npc, str(g["clue"]))
	return res


func to_dict() -> Dictionary:
	return {"played": played.duplicate()}


func from_dict(d: Dictionary) -> void:
	played = SaveSafe.str_map(d.get("played", {}))  # V17.4


# ---------------------------------------------------------------- Senet (race game)
## Simplified Senet: 2 pawns each on a 10-square track. Roll 4 throwing sticks (1-5 steps).
## Landing on a lone enemy pawn sends it back 2 squares. First to bring both pawns off wins.
class Senet:
	extends RefCounted
	const TRACK := 10
	var rng := RandomNumberGenerator.new()
	var pawns: Array = [[0, 0], [0, 0]]  # [player, npc] -> positions (TRACK = off board)
	var turn: int = 0
	var roll: int = 0

	func _init(seed_value: int = 1) -> void:
		rng.seed = seed_value

	func throw() -> int:
		var n := 0
		for i in 4:
			n += rng.randi() % 2
		roll = 5 if n == 0 else n
		return roll

	func legal_moves(side: int) -> Array[int]:
		var out: Array[int] = []
		for i in 2:
			var p: int = pawns[side][i]
			if p >= TRACK:
				continue
			var dest: int = mini(p + roll, TRACK)
			if dest < TRACK and pawns[side][1 - i] == dest:
				continue
			out.append(i)
		return out

	func move(side: int, pawn: int) -> bool:
		if pawn not in legal_moves(side):
			return false
		var dest: int = mini(int(pawns[side][pawn]) + roll, TRACK)
		pawns[side][pawn] = dest
		if dest < TRACK:
			var other := 1 - side
			for j in 2:
				if pawns[other][j] == dest:
					pawns[other][j] = maxi(0, dest - 2)
		return true

	func winner() -> int:
		for s in 2:
			if pawns[s][0] >= TRACK and pawns[s][1] >= TRACK:
				return s
		return -1

	## NPC policy: take the pawn that gets furthest (prefers capture, then bearing off).
	func npc_choice() -> int:
		var best := -1
		var best_score := -1
		for i in legal_moves(1):
			var dest: int = mini(int(pawns[1][i]) + roll, TRACK)
			var score := dest
			if dest < TRACK and (pawns[0][0] == dest or pawns[0][1] == dest):
				score += 20
			if score > best_score:
				best_score = score
				best = i
		return best

	## Play a turn: if no legal move the turn passes. Returns true if a move happened.
	func play(side: int, pawn: int) -> bool:
		var moved := move(side, pawn)
		turn = 1 - side
		return moved

	func pass_turn() -> void:
		turn = 1 - turn


# ---------------------------------------------------------------- Knucklebones
## 3x3 grids. Roll d6, put it in a column. A column scores sum(value * count_of_that_value).
## Placing a die deletes the opponent's dice of the same value in the mirrored column.
class Knucklebones:
	extends RefCounted
	var rng := RandomNumberGenerator.new()
	var grids: Array = [[[], [], []], [[], [], []]]  # grids[side][col] -> Array of dice
	var turn: int = 0
	var roll: int = 0

	func _init(seed_value: int = 1) -> void:
		rng.seed = seed_value

	func throw() -> int:
		roll = rng.randi_range(1, 6)
		return roll

	func can_place(side: int, col: int) -> bool:
		return col >= 0 and col < 3 and grids[side][col].size() < 3

	func place(side: int, col: int) -> bool:
		if not can_place(side, col):
			return false
		grids[side][col].append(roll)
		var other := 1 - side
		var kept: Array = []
		for d: int in grids[other][col]:
			if d != roll:
				kept.append(d)
		grids[other][col] = kept
		turn = other
		return true

	func column_score(side: int, col: int) -> int:
		var total := 0
		var dice: Array = grids[side][col]
		for d: int in dice:
			total += d * dice.count(d)
		return total

	func score(side: int) -> int:
		var t := 0
		for c in 3:
			t += column_score(side, c)
		return t

	func is_over() -> bool:
		for s in 2:
			var full := true
			for c in 3:
				if grids[s][c].size() < 3:
					full = false
			if full:
				return true
		return false

	## -1 while playing, 0 player, 1 npc, 2 tie.
	func winner() -> int:
		if not is_over():
			return -1
		var a := score(0)
		var b := score(1)
		return 0 if a > b else (1 if b > a else 2)

	## NPC: pick the column that maximizes (own score gain + damage to the player).
	func npc_choice() -> int:
		var best := -1
		var best_v := -999
		for c in 3:
			if not can_place(1, c):
				continue
			var gain: int = roll * (grids[1][c].count(roll) + 1) + roll * grids[1][c].count(roll)
			var dmg := 0
			for d: int in grids[0][c]:
				if d == roll:
					dmg += d * grids[0][c].count(d)
			var v := gain + dmg
			if v > best_v:
				best_v = v
				best = c
		return best


# ---------------------------------------------------------------- Deben scales
## Balance: choose weights so the left pan equals the target (in deben). Pure subset-sum check.
static func deben_puzzle(level: int = 0) -> Dictionary:
	var puzzles := [
		{"target": 12, "weights": [1, 2, 5, 7, 10]},
		{"target": 20, "weights": [3, 4, 6, 9, 11]},
		{"target": 18, "weights": [2, 3, 8, 10, 13]},
	]
	return puzzles[clampi(level, 0, puzzles.size() - 1)]


static func deben_check(puzzle: Dictionary, chosen_idx: Array) -> bool:
	var total := 0
	var seen := {}
	for i: int in chosen_idx:
		if i < 0 or i >= puzzle["weights"].size() or seen.has(i):
			return false
		seen[i] = true
		total += int(puzzle["weights"][i])
	return total == int(puzzle["target"])


## A solution always exists (used by tests and the hint button).
static func deben_solve(puzzle: Dictionary) -> Array:
	var w: Array = puzzle["weights"]
	for mask in range(1, 1 << w.size()):
		var idx: Array = []
		for i in w.size():
			if mask & (1 << i):
				idx.append(i)
		if deben_check(puzzle, idx):
			return idx
	return []


# ---------------------------------------------------------------- Papyrus matching
## Each fragment has edge labels; fragments in a row must satisfy right(i) == left(i+1).
const PAPYRUS_FRAGMENTS: Array = [
	{"id": "a", "left": "start", "right": "x1", "text_ar": "بسم الاسم والعهد"},
	{"id": "b", "left": "x1", "right": "x2", "text_ar": "أقرّ البائع بما باع"},
	{"id": "c", "left": "x2", "right": "end", "text_ar": "وشهد على ذلك الشهود"},
]


static func papyrus_check(order: Array) -> bool:
	if order.size() != PAPYRUS_FRAGMENTS.size():
		return false
	var byid := {}
	for f: Dictionary in PAPYRUS_FRAGMENTS:
		byid[f["id"]] = f
	var prev := "start"
	for id: String in order:
		if not byid.has(id) or byid[id]["left"] != prev:
			return false
		prev = byid[id]["right"]
	return prev == "end"
