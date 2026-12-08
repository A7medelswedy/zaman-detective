class_name Skills
extends RefCounted
## V9.0 milestone perks, earned by play and enforced in code (never by the LLM):
## first clue found -> "eagle_eye" (one free hint per case); a solved case -> "reputation"
## (+1 starting trust with every NPC in the next era). Earned perks are announced with a
## toast and listed in the inventory panel.

const DEFS := {
	"eagle_eye": {"name": "عين المحقق", "desc": "تلميح مجاني مرة في كل قضية", "icon": "icon_tool_wedjat"},
	"reputation": {"name": "سمعة العدل", "desc": "ثقة أعلى من البداية في العصر التالي", "icon": "prop_scales"},
}


static func _bag() -> Dictionary:
	if not GameState.has_meta("skills"):
		GameState.set_meta("skills", {"earned": [], "free_hint_case": -1})
	return GameState.get_meta("skills")


static func has(id: String) -> bool:
	return (_bag()["earned"] as Array).has(id)


static func earned() -> Array:
	return _bag()["earned"]


## Award once. Returns the perk's Arabic name when newly earned, "" otherwise.
static func award(id: String) -> String:
	var b := _bag()
	if (b["earned"] as Array).has(id):
		return ""
	(b["earned"] as Array).append(id)
	return str((DEFS.get(id, {}) as Dictionary).get("name", id))


## The eagle_eye effect: one free hint per case. True (and consumed) when available.
static func take_free_hint(case_seq: int) -> bool:
	if not has("eagle_eye"):
		return false
	var b := _bag()
	if int(b["free_hint_case"]) == case_seq:
		return false
	b["free_hint_case"] = case_seq
	return true
