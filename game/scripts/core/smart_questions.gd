class_name SmartQuestions
extends RefCounted
## V20 «سؤال ذكي»: one hidden bonus fact per main-case character, unlocked only by a question the player
## TYPES (never by a suggestion chip). Code matches the words and gives the reward; the line is fixed text
## from content/smart_questions.yaml, so the LLM never decides it. Each fact is found once per game.

const PATH := "res://data/smart_questions.json"
## Clitics that may be glued in front of a word ("والنجوم", "بالمركب") and pronoun endings after it ("مركبك").
const PREFIXES := ["", "و", "ف", "ب", "ل", "ك", "ال", "وال", "بال", "فال", "لل", "كال", "وب", "ول"]
const SUFFIXES := ["", "ك", "ه", "ها", "هم", "كم", "ي", "نا", "كو", "ين"]

var data: Dictionary = {}
var found: Dictionary = {}  # "<era>/<npc>" -> true


static func load_default() -> SmartQuestions:
	var s := SmartQuestions.new()
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			s.data = parsed
	return s


## True when every word of `pattern` appears in `words` as a whole word (clitics allowed around it).
static func pattern_hits(pattern: String, words: PackedStringArray) -> bool:
	for w in IntentMatcher.normalize(pattern).split(" ", false):
		var ok := false
		for t in words:
			if _word_matches(t, w):
				ok = true
				break
		if not ok:
			return false
	return true


static func _word_matches(token: String, w: String) -> bool:
	for p: String in PREFIXES:
		if not token.begins_with(p):
			continue
		var rest := token.substr(p.length())
		for s: String in SUFFIXES:
			if rest == w + s:
				return true
	return false


func entry(era_id: String, npc_id: String) -> Dictionary:
	var eras: Dictionary = data.get("eras", {})
	var era: Dictionary = eras.get(era_id, {})
	return era.get(npc_id, {})


## The bonus for a typed sentence, or {} (chip text, no match, or already found).
## Returns {line, note, coins}; marks the fact found.
func try_typed(era_id: String, npc_id: String, text: String, typed: bool) -> Dictionary:
	if not typed:
		return {}
	var key := "%s/%s" % [era_id, npc_id]
	if found.has(key):
		return {}
	var e := entry(era_id, npc_id)
	if e.is_empty():
		return {}
	var words := IntentMatcher.normalize(text).split(" ", false)
	for pat in e.get("patterns", []):
		if pattern_hits(str(pat), words):
			found[key] = true
			return {"line": str(e.get("line_ar", "")), "note": str(e.get("note_ar", "")),
				"coins": int(data.get("reward_coins", 0))}
	return {}


func notes(era_id: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in found:
		if key.begins_with(era_id + "/"):
			out.append(str(entry(era_id, key.get_slice("/", 1)).get("note_ar", "")))
	return out


func count_in(era_id: String) -> Vector2i:
	var eras: Dictionary = data.get("eras", {})
	var total := (eras.get(era_id, {}) as Dictionary).size()
	var got := 0
	for key: String in found:
		if key.begins_with(era_id + "/"):
			got += 1
	return Vector2i(got, total)


func to_dict() -> Dictionary:
	return {"found": found.keys()}


func from_dict(d: Dictionary) -> void:
	found.clear()
	for k in d.get("found", []):
		found[str(k)] = true
