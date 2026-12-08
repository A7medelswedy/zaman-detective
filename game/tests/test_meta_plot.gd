extends GutTest
## V3.6 meta-plot: traces, hub lines, finale gate, two endings.

var m: MetaPlot


func before_each() -> void:
	m = MetaPlot.new()


func test_loaded_three_acts_each_with_trace() -> void:
	assert_true(m.is_loaded())
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		assert_false(m.trace_for(era).is_empty(), era)
		assert_ne(m.inner_voice(era, "arrival"), "")
		assert_ne(m.inner_voice(era, "trace"), "")
	assert_eq(m.act_number("fatimid"), 3)


func test_hub_lines_progress_by_act() -> void:
	assert_gt(m.hub_lines(0).size(), 0)
	assert_gt(m.hub_lines(1).size(), m.act("pharaonic")["hub_before"].size())  # after-line + next act
	var fin := m.hub_lines(3)
	assert_eq(fin, m.data["finale"]["hub_lines"])


func test_finale_needs_all_fragments_and_traces() -> void:
	assert_false(m.finale_ready(["a", "b", "c"], ["a", "b"]))
	assert_false(m.finale_ready(["a", "b"], ["a", "b", "c"]))
	assert_true(m.finale_ready(["a", "b", "c"], ["a", "b", "c"]))


func test_mercy_gates_the_witness_ending() -> void:
	assert_eq(m.mercy_score([]), 0)
	assert_eq(m.ending_for("expose", 0), "keeper")
	assert_eq(m.ending_for("spare", 0), "", "locked without mercy")
	var mercy := m.mercy_score(["prehistoric:taught_fire", "echo:fire_legend"])
	assert_eq(mercy, 2)
	assert_eq(m.ending_for("spare", mercy), "witness")
	assert_eq(m.mercy_score(["prehistoric:shamed_culprit", "pharaonic:deadline_missed"]), -2)


func test_both_endings_have_text_and_history() -> void:
	for id in ["keeper", "witness"]:
		var e := m.ending(id)
		assert_ne(str(e.get("text_ar", "")), "")
		assert_gte(e.get("history_ar", []).size(), 2)


func test_gamestate_award_fragment_adds_trace_and_finale() -> void:
	var gs := GameState
	var saved_f := gs.fragments.duplicate()
	var saved_t := gs.traces.duplicate()
	gs.fragments.clear()
	gs.traces.clear()
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		assert_false(gs.finale_ready())
		gs.award_fragment(era)
	assert_eq(gs.traces.size(), 3)
	assert_true(gs.finale_ready())
	gs.fragments.assign(saved_f)
	gs.traces.assign(saved_t)


func test_hub_and_finale_text_render() -> void:
	assert_string_contains(PortalHub.archivist_text(0), "أمين الأرشيف")
	var e := FinaleScreen.ending_text(m.ending("keeper"))
	assert_string_contains(e, "حارس الزمن")


## V19 finale: the Forger's mirror line comes from the player's own flags.
func test_mirror_line_follows_flags() -> void:
	assert_true(m.mirror_line(["prehistoric:taught_fire"]).contains("سامحت"))
	assert_true(m.mirror_line(["prehistoric:shamed_culprit"]).contains("فضحت"))
	assert_ne(m.mirror_line([]), "", "a default line when no flag matches")
	assert_true(m.mirror_line(["pharaonic:deadline_missed", "fatimid:deadline_missed"]).contains("2"))


func test_link_question_has_exactly_one_right_answer() -> void:
	var right := 0
	for o: Dictionary in m.link_question().get("options", []):
		if m.link_correct(str(o["id"])):
			right += 1
	assert_eq(right, 1)
	assert_ne(m.closing_line(), "")


func test_finale_steps_never_hide_text_and_locked_choice_says_why() -> void:
	var saved_frag := GameState.fragments.duplicate()
	for era: String in ["prehistoric", "pharaonic", "fatimid"]:
		if not GameState.fragments.has(era):
			GameState.fragments.append(era)
	var f := FinaleScreen.new()
	add_child_autofree(f)
	assert_eq(f.step, "scene")
	assert_eq(f._actions.get_child_count(), 1, "only 'continue' under the scene text")
	f.show_link()
	assert_eq(f.step, "link")
	assert_false(f.answer_link("same_tool"))
	assert_true(f.answer_link("archivist_knew"))
	assert_eq(f.step, "choice")
	var locked_reason_shown := false
	for b: Button in f._actions.get_children():
		if b.disabled:
			locked_reason_shown = b.text.contains("محتاج رحمة")
		else:
			assert_true(b.text.contains("النتيجة"), "an open choice previews its consequence")
	if GameState.mercy() < 1:
		assert_true(locked_reason_shown, "the locked Witness ending says why")
	assert_eq(f.choose("expose"), "keeper")
	assert_true(f._text.text.contains("الحقيقة مش اللي مكتوب"))
	GameState.fragments = saved_frag


## V19: each era's Forger trace is an object at the era start, found by hand.
func test_each_trace_is_a_findable_object_at_the_start() -> void:
	for era in ["prehistoric", "pharaonic", "fatimid"]:
		var oid := str(m.trace_for(era).get("object_id", ""))
		assert_ne(oid, "", era)
		assert_eq(m.trace_era_for_object(oid), era)
		var d := CaseEngine.load_era_file("res://data/eras/%s.json" % era)
		var start := str(d["map"]["start"])
		var placed := false
		for loc: Dictionary in d["map"]["locations"]:
			if str(loc["id"]) == start and (loc.get("object_cells", {}) as Dictionary).has(oid):
				placed = true
		assert_true(placed, "%s: trace object sits in the start location" % era)
	assert_eq(m.trace_era_for_object("o_fish_rack"), "")
