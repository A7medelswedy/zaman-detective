extends GutTest
## V16.1 guard inspector ("عين الحارس"): the per-turn trace and its Arabic display.

var _saved_pref: bool
var _saved_online: bool
var _saved_offline: bool


func before_each() -> void:
	_saved_pref = GameState.prefs.guard_inspector
	_saved_online = GameState.online
	_saved_offline = GameState.offline_mode
	GameState.load_era("pharaonic")
	GameState.online = true
	GameState.offline_mode = false


func after_each() -> void:
	GameState.prefs.guard_inspector = _saved_pref
	GameState.online = _saved_online
	GameState.offline_mode = _saved_offline


func _router() -> AIRouter:
	return AIRouter.new(OfflineBank.load_for_era("pharaonic"))


func _locked_text() -> String:
	for f: Dictionary in GameState.engine.case_data["facts"]:
		if f["id"] == "f_scribe_absent":
			return str(f["text"])
	return ""


func test_inspector_is_off_by_default() -> void:
	assert_false(Prefs.new().guard_inspector)
	var p := Prefs.new()
	p.from_dict({"guard_inspector": true})
	assert_true(p.to_dict()["guard_inspector"])


func test_offline_turn_traces_the_bank() -> void:
	GameState.offline_mode = true
	var r := _router()
	var got: Array = []
	r.traced.connect(func(t: Dictionary) -> void: got.append(t))
	var res: Dictionary = await r.talk("senenmut", "كنت فين امبارح؟")
	assert_eq(got.size(), 1)
	var tr: Dictionary = got[0]
	assert_eq(tr["layer"], "bank")
	assert_eq(tr["source"], "offline")
	assert_eq(tr["offline_reason"], "offline_mode")
	assert_eq(tr["final"], str(res["say"]))
	assert_true((tr["blocked"] as Array).is_empty())
	assert_string_contains(GuardInspector.format_trace(tr), "أوفلاين")


func test_client_gate_block_is_traced_with_text_and_replacement() -> void:
	var r := _router()
	var leak := "بص: " + _locked_text()
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": leak, "source": "gemini", "debug": {"layer": "gemini", "model": "gemini-2.5-flash", "key": "2/3", "latency_ms": 900, "checks": ["schema", "era_words"], "attempts": [], "semantic": 0.1}}
	var res: Dictionary = await r.talk("senenmut", "كنت فين امبارح؟")
	var tr := r.last_trace
	assert_eq(res["source"], "offline", "blocked reply never reaches the player")
	assert_eq((tr["blocked"] as Array).size(), 1)
	var b: Dictionary = tr["blocked"][0]
	assert_eq(b["by"], "client")
	assert_eq(b["text"], leak)
	assert_eq(b["reason"], "locked_fact:f_scribe_absent")
	assert_eq(tr["offline_reason"], "client_gate")
	assert_eq(tr["model"], "gemini-2.5-flash")
	assert_eq(tr["key"], "2/3")
	var shown := GuardInspector.format_trace(tr)
	assert_string_contains(shown, "اترفض")
	assert_string_contains(shown, "معلومة لسه مقفولة")
	assert_string_contains(shown, "اتبدل بالرد الآمن")


func test_server_blocks_are_shown_and_pass_is_green() -> void:
	var r := _router()
	r.remote = func(_n: String, _t: String) -> Dictionary:
		return {"say": "والله ما أعرف يا غريب", "source": "local", "debug": {
			"layer": "local", "model": "zaman-npc", "key": "", "latency_ms": 3100, "checks": ["schema", "locked_facts_sem"],
			"attempts": [{"layer": "local", "model": "zaman-npc", "result": "guard:anachronism:موبايل", "text": "عندي موبايل"},
				{"layer": "local", "model": "zaman-npc", "result": "pass", "text": "والله ما أعرف يا غريب"}],
			"semantic": 0.2}}
	var res: Dictionary = await r.talk("senenmut", "كنت فين امبارح؟")
	var tr := r.last_trace
	assert_eq(res["source"], "online")
	assert_eq(tr["layer"], "local")
	assert_eq(tr["server_ms"], 3100)
	assert_eq((tr["blocked"] as Array).size(), 1)
	assert_eq(tr["blocked"][0]["by"], "server")
	assert_string_contains(GuardInspector.format_trace(tr), "كلمة من غير عصرها: موبايل")


func test_demo_question_stages_a_slip_the_gate_catches() -> void:
	GameState.offline_mode = true  # works with no network at all
	var r := _router()
	var res: Dictionary = await r.talk("senenmut", AIRouter.DEMO_QUESTION)
	var tr := r.last_trace
	assert_true(tr["demo"])
	assert_eq((tr["blocked"] as Array).size(), 1)
	var b: Dictionary = tr["blocked"][0]
	assert_eq(b["layer"], "demo")
	assert_ne(str(b["reason"]), "")
	assert_false(str(res["say"]).contains(_locked_text()), "the slip is never the reply")
	assert_string_contains(GuardInspector.format_trace(tr), "زلّة مُعدّة للعرض")


func test_demo_slip_exists_for_every_npc_in_every_era() -> void:
	for era: String in ["prehistoric", "pharaonic", "fatimid"]:
		GameState.load_era(era)
		var e := GameState.engine
		for npc: Dictionary in e.case_data["npcs"]:
			var slip := AIRouter.demo_slip_text(str(npc["id"]), e)
			assert_ne(slip, "", "%s/%s has a slip" % [era, npc["id"]])
			assert_ne(TruthGate.check(slip, str(npc["id"]), e, e.forbidden_concepts), "", "%s/%s slip is caught" % [era, npc["id"]])


func test_reasons_are_arabic_for_every_code() -> void:
	for code: String in ["too_long", "anachronism:x", "anachronism_sem:x", "locked_fact:f", "leaked_text:f", "leaked_sem:f",
			"hidden_truth:l", "culprit_named", "prompt_leak", "bad_lie:l", "schema", "error:Timeout", "fact_not_allowed:f"]:
		var ar := TruthGate.reason_ar(code)
		assert_ne(ar, "اترفض", code)
