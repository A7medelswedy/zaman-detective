class_name IntentMatcher
extends RefCounted
## Offline intent classifier (no model): normalized Arabic keyword match +
## character-trigram similarity against example phrasings. Intent order in the
## data file is the tie-break priority (injection first).

const PREFIXES: Array[String] = ["", "و", "ب", "ل", "ف", "ك", "ال", "وال", "بال", "لل", "ولل", "فال", "كال", "ب", "ي", "ت"]
const SUFFIXES: Array[String] = ["", "ك", "ه", "ها", "نا", "كم", "ي", "ات", "ين", "ون"]
const THRESHOLD := 1.0
const TRIGRAM_MIN := 0.55

## intent -> {keywords: Array[String] (normalized), examples: Array[String] (normalized)}
var intents: Dictionary = {}


func load_intents(raw: Dictionary) -> void:
	intents.clear()
	for intent_id: String in raw:
		var d: Dictionary = raw[intent_id]
		var kws: Array[String] = []
		for k in d.get("keywords", []):
			var nk := normalize(str(k))
			if nk != "":
				kws.append(nk)
		var exs: Array[String] = []
		for e in d.get("examples", []):
			exs.append(normalize(str(e)))
		intents[intent_id] = {"keywords": kws, "examples": exs}


## Strip diacritics/tatweel/punctuation, unify letter variants, lowercase latin.
static func normalize(s: String) -> String:
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 0x064B and c <= 0x0652) or c == 0x0670 or c == 0x0640:
			continue
		match c:
			0x0623, 0x0625, 0x0622, 0x0671:
				out += "ا"
			0x0649:
				out += "ي"
			0x0629:
				out += "ه"
			0x0624:
				out += "و"
			0x0626:
				out += "ي"
			_:
				var ch := String.chr(c)
				var is_letter := (
					(c >= 0x0621 and c <= 0x064A)
					or (c >= 0x30 and c <= 0x39)
					or (c >= 0x61 and c <= 0x7A)
					or (c >= 0x41 and c <= 0x5A)
				)
				out += ch.to_lower() if is_letter else " "
	var parts := out.split(" ", false)
	return " ".join(parts)


static func _trigrams(s: String) -> Dictionary:
	var t := " " + s + " "
	var d := {}
	for i in range(t.length() - 2):
		d[t.substr(i, 3)] = true
	return d


static func similarity(a: String, b: String) -> float:
	if a == "" or b == "":
		return 0.0
	var ta := _trigrams(a)
	var tb := _trigrams(b)
	var inter := 0
	for k in ta:
		if tb.has(k):
			inter += 1
	var union := ta.size() + tb.size() - inter
	return float(inter) / float(union) if union > 0 else 0.0


func _token_matches(token: String, kw: String) -> bool:
	if token == kw:
		return true
	for p in PREFIXES:
		if p != "" and token.begins_with(p):
			var rest := token.substr(p.length())
			if rest == kw:
				return true
			for sfx in SUFFIXES:
				if sfx != "" and rest == kw + sfx:
					return true
	for sfx in SUFFIXES:
		if sfx != "" and token == kw + sfx:
			return true
	return false


func _keyword_hit(tokens: PackedStringArray, padded: String, kw: String) -> bool:
	if kw.contains(" "):
		return padded.contains(" " + kw + " ")
	for t in tokens:
		if _token_matches(t, kw):
			return true
	return false


## Returns {intent, score}. Unknown when nothing reaches the threshold.
func classify(text: String) -> Dictionary:
	var norm := normalize(text)
	if norm == "":
		return {"intent": "unknown", "score": 0.0}
	var tokens := norm.split(" ", false)
	var padded := " " + norm + " "
	var best := "unknown"
	var best_score := 0.0
	for intent_id: String in intents:
		var d: Dictionary = intents[intent_id]
		var score := 0.0
		for kw: String in d["keywords"]:
			if _keyword_hit(tokens, padded, kw):
				score += 1.0 + 0.5 * float(kw.count(" "))
		var best_sim := 0.0
		for ex: String in d["examples"]:
			best_sim = maxf(best_sim, similarity(norm, ex))
		if best_sim >= TRIGRAM_MIN:
			score += best_sim * 2.0
		if score > best_score + 0.0001:
			best_score = score
			best = intent_id
	if best_score < THRESHOLD:
		return {"intent": "unknown", "score": best_score}
	return {"intent": best, "score": best_score}
