class_name LearningReport
extends RefCounted
## End-of-case learning report and ending grade. Pure logic, no AI: everything here is counted
## from the case data and what the player actually did. Used by the educator mode (a teacher can
## read or print it) and by the ending screen.
##
## Ending grades (data-driven by evidence quality, not by a script):
##   justice    right culprit, at least 80% of the real clues found
##   narrow     right culprit, less than 80% of the clues (a lucky or rushed verdict)
##   wrongful   wrong person accused
##   unresolved the case was never accused

const KEY_CLUE_RATIO := 0.8


## Clues that matter (red herrings are not counted against the player).
static func key_clues(engine: CaseEngine) -> Array:
	var out: Array = []
	for c: Dictionary in engine.case_data.get("clues", []):
		if not bool(c.get("red_herring", false)):
			out.append(str(c.get("id", "")))
	return out


static func clue_ratio(engine: CaseEngine) -> float:
	var keys := key_clues(engine)
	if keys.is_empty():
		return 1.0
	var have := 0
	for id: String in keys:
		if id in engine.owned_clues:
			have += 1
	return float(have) / float(keys.size())


## accused_id "" means the player never accused anyone.
static func ending_id(engine: CaseEngine, accused_id: String) -> String:
	if accused_id == "":
		return "unresolved"
	if accused_id != str(engine.case_data.get("culprit_id", "")):
		return "wrongful"
	return "justice" if clue_ratio(engine) >= KEY_CLUE_RATIO else "narrow"


static func ending_text(id: String) -> String:
	match id:
		"justice":
			return "العدل تحقق: المتهم الحقيقي أُدين وأدلتك كاملة."
		"narrow":
			return "المتهم صحيح لكن أدلتك ناقصة. الحكم صمد بصعوبة، والتاريخ يحتاج دليلاً أكثر."
		"wrongful":
			return "اتُّهم بريء. في كل عصر، الحكم بلا دليل ظلم."
		_:
			return "القضية بقيت مفتوحة."


## Markdown report in Arabic. era_data is the whole era JSON (for history_note, quiz and case title).
static func build(engine: CaseEngine, era_data: Dictionary, accused_id: String = "") -> String:
	var c := engine.case_data
	var end_id := ending_id(engine, accused_id)
	var lines: Array[String] = []
	lines.append("# تقرير التعلّم: %s" % str(c.get("title", "")))
	lines.append("")
	lines.append("**النهاية:** %s" % ending_text(end_id))
	lines.append("**الأدلة المهمة:** %d%%" % int(round(clue_ratio(engine) * 100.0)))
	lines.append("**الأكاذيب التي كُسرت:** %d من %d" % [engine.broken_lies.size(), c.get("lies", []).size()])
	lines.append("")
	lines.append("## ما تعلّمته عن العصر")
	var note := str(era_data.get("history_note", ""))
	if note != "":
		lines.append(note)
	var rh: Dictionary = c.get("real_history", {})
	if not rh.is_empty():
		lines.append("")
		lines.append("**%s**" % str(rh.get("title_ar", "")))
		lines.append(str(rh.get("source_ar", "")))
	lines.append("")
	lines.append("## الحقائق التي اكتشفتها")
	for fid: String in engine.unlocked_facts:
		lines.append("- %s" % _fact_text(c, fid))
	if engine.unlocked_facts.is_empty():
		lines.append("- لا شيء بعد")
	lines.append("")
	lines.append("## المصادر")
	var era_id := str(engine.era_id)
	var any := false
	for e: Dictionary in Codex.ENTRIES:
		if str(e.get("era", "")) == era_id and Codex.source_of(str(e["id"])) != "":
			lines.append("- %s: %s" % [str(e["title"]), Codex.source_of(str(e["id"]))])
			any = true
	if not any:
		lines.append("- لا مصادر مسجّلة")
	lines.append("")
	lines.append("> الحبكة والأشخاص خيال. النصّ التاريخي أعلاه هو الجزء الواقعي، وكل عنصر فيه له مصدر مذكور. ما لم يُتحقق منه يُكتب 'قيد التحقق'.")
	return "\n".join(lines)


static func _fact_text(c: Dictionary, fid: String) -> String:
	for f: Dictionary in c.get("facts", []):
		if str(f.get("id", "")) == fid:
			return str(f.get("text", ""))
	return fid
