extends GutTest
## V13.3: the next step shown to the player (Hints.step) is always doable, always makes progress,
## and following nothing but it reaches the accusation in every case. No dead ends, no culprit names.

const ERAS := ["prehistoric", "pharaonic", "fatimid"]


func _progress(e: CaseEngine) -> int:
	return e.owned_clues.size() + e.broken_lies.size() + e.recorded_statements.size() + e.unlocked_facts.size()


func _do(e: CaseEngine, bank: OfflineBank, s: Dictionary) -> void:
	match str(s["kind"]):
		"start":
			for o: Dictionary in e.objects:
				if e.examine(str(o["id"])) != "":
					return
			for npc: Dictionary in e.case_data.get("npcs", []):
				bank.reply_for_intent(str(npc["id"]), "ask_about_crime", e)
		"examine":
			for o: Dictionary in e.objects:
				if str(o.get("name_ar", "")) == str(s["object"]):
					e.examine(str(o["id"]))
		"trust":  # V19: talk kindly (greet + polite words) until the witness trusts the player, then ask
			for i in 12:
				GameState.brain.observe_turn(str(s["who"]), "السلام عليكم، لو سمحت يا حضرتك", "greet", e)
				if bank.reply_for_intent(str(s["who"]), "ask_about_crime", e) != {} and Hints.step(e)["kind"] != "trust":
					break
		"ask", "ask_liar":
			bank.reply_for_intent(str(s["who"]), "ask_about_crime", e)
		"confront":
			for st: Dictionary in e.recorded_statements.duplicate():
				Confront.attempt(e, str(st["lie_id"]), str(s["clue"]))


## Offline, an NPC never names themselves like a narrator when giving a fact.
func test_npcs_tell_their_facts_in_their_own_voice() -> void:
	for era: String in ERAS:
		GameState.load_era(era)
		var bank := OfflineBank.load_for_era(era)
		for case_id: String in GameState.case_board.case_ids():
			var case_data: Dictionary = GameState.case_board.get_case(case_id)
			var texts := {}
			for f: Dictionary in case_data.get("facts", []):
				texts[f["id"]] = str(f["text"])
			for npc: Dictionary in case_data.get("npcs", []):
				var own: Dictionary = bank.data.get("fact_lines", {}).get(npc["id"], {})
				var first_name := str(npc["name"]).split(" ")[0]
				for fid: String in npc.get("knows", []):
					if str(texts.get(fid, "")).begins_with(first_name + " "):
						assert_true(own.has(fid), "%s %s %s: needs a first-person line" % [case_id, npc["id"], fid])


func test_story_difficulty_shows_where_to_go() -> void:
	GameState.load_era("pharaonic")
	var meter: CaseMeter = add_child_autofree(CaseMeter.new())
	var before := GameState.prefs.difficulty
	GameState.prefs.difficulty = "story"
	meter.refresh(GameState.engine)
	assert_string_contains(meter._label.text, Hints.next_hint(GameState.engine))
	GameState.prefs.difficulty = "detective"
	meter.refresh(GameState.engine)
	assert_string_contains(meter._label.text, Hints.objective(GameState.engine))
	GameState.prefs.difficulty = before


func test_following_the_next_step_always_reaches_the_accusation() -> void:
	for era: String in ERAS:
		GameState.load_era(era)
		var bank := OfflineBank.load_for_era(era)
		for case_id: String in GameState.case_board.case_ids():
			assert_true(GameState.case_board.open_case(GameState.engine, case_id), case_id + ": opens")
			var e := GameState.engine
			var stalled := 0
			var moves := 0
			while moves < 80:
				var s := Hints.step(e)
				if s["kind"] == "accuse":
					break
				assert_ne(Hints.objective(e), "", case_id + ": objective text")
				var hint := Hints.next_hint(e)
				assert_false(hint.is_empty() or hint.contains("«»") or hint.contains("  "), "%s: hint %s" % [case_id, s])
				var before := _progress(e)
				_do(e, bank, s)
				# one repeat is fine (an NPC answers in several turns), a longer stall is a dead end
				stalled = 0 if _progress(e) > before else stalled + 1
				if stalled > 2:
					fail_test("%s: stuck on %s (clues %s, broken %s)" % [case_id, s, e.owned_clues, e.broken_lies])
					break
				moves += 1
			assert_eq(Hints.step(e)["kind"], "accuse", "%s: ends ready to accuse after %d moves" % [case_id, moves])
			for step: Dictionary in e.case_data.get("solution_path", []):
				if step.has("clue"):
					assert_has(e.owned_clues, str(step["clue"]), case_id + ": needed clue")
				if step["op"] == "confront":
					assert_has(e.broken_lies, str(step["lie"]), case_id + ": needed lie")
			GameState.case_board.mark_solved(case_id)
