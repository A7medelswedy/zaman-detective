class_name Hints
extends RefCounted
## V4.3 + V13.3: next step, contextual hint and notebook auto-summary. Pure functions of CaseEngine.
## The free objective line says WHAT to do; the paid hint also says WHERE. Neither names the culprit.


## The next useful move: {kind: none|start|confront|ask_liar|ask|examine|accuse|solved, clue, who, object}.
static func step(engine: CaseEngine) -> Dictionary:
	var c := engine.case_data
	if c.is_empty():
		return {"kind": "none"}
	if engine.solved:
		return {"kind": "solved"}
	if engine.owned_clues.is_empty():
		return {"kind": "start"}
	var unheard := {}  # a lie the player can already break but has not heard yet
	for cid in engine.owned_clues:
		for lid in engine.get_clue(cid).get("contradicts", []):
			if str(lid) in engine.broken_lies:
				continue
			var who := str(engine.get_lie(str(lid)).get("npc_id", ""))
			for s: Dictionary in engine.recorded_statements:
				if s["lie_id"] == str(lid):
					return {"kind": "confront", "clue": str(cid), "who": who}
			if unheard.is_empty():
				unheard = {"kind": "ask_liar", "clue": str(cid), "who": who}
	if not unheard.is_empty():
		return unheard
	var testimony := {}
	for cl: Dictionary in c.get("clues", []):
		var cid := str(cl.get("id", ""))
		if cid in engine.owned_clues or not engine.clue_available(cid):
			continue
		if str(cl.get("source", "")) == "npc":
			if testimony.is_empty():
				testimony = {"kind": "ask", "who": str(cl.get("location_or_npc", ""))}
			continue
		for o: Dictionary in engine.objects:
			if str(o.get("gives_clue", "")) == cid:
				return {"kind": "examine", "object": str(o.get("name_ar", ""))}
	if not testimony.is_empty():
		return testimony
	var shy := _trust_locked(engine)   # V19: evidence behind dialogue
	if shy != "":
		return {"kind": "trust", "who": shy}
	# nothing left to collect right now: a lie the player has not heard may be what blocks progress
	for l: Dictionary in c.get("lies", []):
		if str(l.get("id", "")) not in engine.broken_lies:
			return {"kind": "ask_liar", "clue": "", "who": str(l.get("npc_id", ""))}
	return {"kind": "accuse"}


## Short, free, always on screen (CaseMeter).
static func objective(engine: CaseEngine) -> String:
	match str(step(engine)["kind"]):
		"start":  # V20: name the first person, so a stranger knows whom to walk to
			var first: Array = engine.case_data.get("npcs", [])
			if not first.is_empty() and str((first[0] as Dictionary).get("name", "")) != "":
				return "ابدأ بـ%s: كلّمه (E) وافحص الحاجات" % str((first[0] as Dictionary)["name"])
			return "كلّم الناس (E) وافحص الحاجات"
		"confront":
			return "فيه كلام بيكدّبه دليلك: «واجهه»"
		"ask_liar":
			return "اسأل الناس عن الحادثة وكانوا فين"
		"ask":
			return "فيه شاهد لسه عنده كلام"
		"trust":
			return "فيه شاهد لسه مش واثق فيك: اتكلم معاه بأدب"
		"examine":
			return "فيه أثر لسه ما اتفحصش"
		"accuse":
			if engine.case_data.has("trial") or engine.case_data.has("defense_trial"):
				return "ترافع في المحكمة (C)، أو اتّهم من الدفتر (N)"
			return "افتح الدفتر (N) واتّهم الفاعل"
		"solved":
			return "القضية اتقفلت"
	return ""


static func next_hint(engine: CaseEngine) -> String:
	var s := step(engine)
	var who := str(engine.get_npc(str(s.get("who", ""))).get("name", ""))
	match str(s["kind"]):
		"start":
			return "ابدأ بفحص الحاجات اللي حواليك، وكلّم الناس (E)."
		"confront":
			return "عندك دليل بيكدّب كلام %s: افتح الحوار واختار «واجهه»." % who
		"ask_liar":
			return "اسأل %s عن الحادثة وعن المكان وقتها." % who
		"ask":
			return "ارجع اسأل %s عن الحادثة." % who
		"trust":
			return "%s عنده كلام بس لسه مش واثق فيك. سلّم واتكلم بأدب كام مرة وبعدين اسأله." % who
		"examine":
			return "افحص «%s»." % str(s["object"])
		"accuse":
			if engine.case_data.has("trial") or engine.case_data.has("defense_trial"):
				return "كل الأدلة معاك. اضغط C وترافع في المحكمة، وبعدها اتّهم الفاعل من الدفتر (N)."
			return "كل الأدلة معاك. افتح الدفتر (N) واتّهم الفاعل."
		"solved":
			return "القضية اتحلت. روّح عالبوابة."
	return ""


## Game minutes a hint costs under the current difficulty.
static func cost(prefs: Prefs) -> int:
	return int(prefs.rules()["hint_cost"])


## Notebook auto-summary: what the player knows, in a few lines.
static func summary(engine: CaseEngine) -> String:
	var c := engine.case_data
	if c.is_empty():
		return ""
	var lines: Array[String] = []
	lines.append("القضية: %s" % str(c.get("title", "")))
	lines.append("الأدلة: %d/%d" % [engine.owned_clues.size(), c.get("clues", []).size()])
	for cid in engine.owned_clues:
		lines.append("• " + str(engine.get_clue(cid).get("text", cid)))
	lines.append("الكدب المكشوف: %d/%d" % [engine.broken_lies.size(), c.get("lies", []).size()])
	return "\n".join(lines)


## V19: an NPC testimony whose only missing requirement is trust (the player must talk kindly first).
static func _trust_locked(engine: CaseEngine) -> String:
	for cl: Dictionary in engine.case_data.get("clues", []):
		var cid := str(cl.get("id", ""))
		if cid in engine.owned_clues or str(cl.get("source", "")) != "npc":
			continue
		var who := str(cl.get("location_or_npc", ""))
		var only_trust := false
		var blocked := false
		for r in cl.get("requires", []):
			if engine.condition_met(str(r), who):
				continue
			if str(r).begins_with("trust>="):
				only_trust = true
			else:
				blocked = true
		if only_trust and not blocked:
			return who
	return ""
