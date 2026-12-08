class_name QuestLog
extends RefCounted
## V3.7 quest log: derived from CaseEngine state (no extra saved data). Pure function of the case.


static func build(engine: CaseEngine) -> Array:
	var c := engine.case_data
	var out: Array = []
	if c.is_empty():
		return out
	var lies: Array = c.get("lies", [])
	var clues: Array = c.get("clues", [])
	out.append({"id": "main", "text": str(c.get("title", "")), "done": engine.solved})
	out.append({"id": "lies", "text": "كشف الكدب %d/%d" % [engine.broken_lies.size(), lies.size()], "done": not lies.is_empty() and engine.broken_lies.size() >= lies.size()})
	out.append({"id": "clues", "text": "الأدلة %d/%d" % [engine.owned_clues.size(), clues.size()], "done": not clues.is_empty() and engine.owned_clues.size() >= clues.size()})
	out.append({"id": "accuse", "text": "اتهم الفاعل", "done": engine.solved})
	return out


static func as_text(engine: CaseEngine) -> String:
	var lines: Array[String] = []
	for q: Dictionary in build(engine):
		lines.append(("[x] " if q["done"] else "[ ] ") + str(q["text"]))
	return "\n".join(lines)
