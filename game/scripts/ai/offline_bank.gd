class_name OfflineBank
extends RefCounted
## L4 of the AI router: hand-written replies chosen by intent + case state.
## Case-relevant lines (lies, facts, npc clues) always come from the CaseEngine data,
## so an offline reply can never reveal something that is not yet unlocked.

const CASE_INTENTS: Array[String] = ["ask_about_crime", "ask_alibi", "accuse_direct"]

var data: Dictionary = {}
var matcher := IntentMatcher.new()
var _counters: Dictionary = {}


static func load_for_era(era_id: String) -> OfflineBank:
	var bank := OfflineBank.new()
	var path := "res://data/offline/%s.json" % era_id
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			bank.data = parsed
	bank.matcher.load_intents(bank.data.get("intents", {}))
	return bank


func _pick(key: String, arr: Array) -> String:
	if arr.is_empty():
		return ""
	var i: int = int(_counters.get(key, 0))
	_counters[key] = i + 1
	return str(arr[i % arr.size()])


func _npc_lines(npc_id: String, intent: String) -> Array:
	return data.get("npcs", {}).get(npc_id, {}).get(intent, [])


## Returns {say, intent, revealed_fact_ids, source}. Mutates the engine only via its checked API.
func reply(npc_id: String, text: String, engine: CaseEngine) -> Dictionary:
	var intent: String = matcher.classify(text)["intent"]
	return reply_for_intent(npc_id, intent, engine)


func reply_for_intent(npc_id: String, intent: String, engine: CaseEngine) -> Dictionary:
	var revealed: Array = []
	var say := ""
	if intent in CASE_INTENTS:
		var res := _case_reply(npc_id, intent, engine)
		say = res["say"]
		revealed = res["revealed"]
	else:
		say = _pick(npc_id + ":" + intent, _npc_lines(npc_id, intent))
		if say == "":
			say = _pick(npc_id + ":unknown", _npc_lines(npc_id, "unknown"))
		if say == "":
			say = "..."
	return {"say": say, "intent": intent, "revealed_fact_ids": revealed, "source": "offline"}


## The case line a case question must produce whoever phrased the reply: the NPC's next testimony clue
## (granted here), else their standing lie if the notebook does not hold it yet. "" when nothing is due.
func case_claim(npc_id: String, e: CaseEngine) -> String:
	for cl: Dictionary in e.case_data.get("clues", []):
		if cl.get("source", "") == "npc" and cl.get("location_or_npc", "") == npc_id:
			if cl["id"] not in e.owned_clues and e.ask_for_clue(npc_id, str(cl["id"])) != "":
				return str(cl["text"])
	for lie_id in e.get_npc(npc_id).get("lies", []):
		if lie_id not in e.broken_lies:
			for s: Dictionary in e.recorded_statements:
				if s["lie_id"] == lie_id:
					return ""
			e.record_statement(npc_id, str(lie_id))
			return str(e.get_lie(lie_id).get("false_statement", ""))
	return ""


## State-aware: npc clue -> unbroken lie -> next allowed fact -> "nothing more".
func _case_reply(npc_id: String, intent: String, e: CaseEngine) -> Dictionary:
	var prefixes: Array = data.get("case_prefix", {}).get(npc_id, [""])
	var pre := _pick(npc_id + ":prefix", prefixes) if intent != "ask_about_crime" else ""
	for cl: Dictionary in e.case_data.get("clues", []):
		if cl.get("source", "") == "npc" and cl.get("location_or_npc", "") == npc_id:
			if cl["id"] not in e.owned_clues and e.ask_for_clue(npc_id, str(cl["id"])) != "":
				return {"say": str(cl["text"]), "revealed": []}
	for lie_id in e.get_npc(npc_id).get("lies", []):
		if lie_id not in e.broken_lies:
			e.record_statement(npc_id, str(lie_id))
			return {"say": pre + str(e.get_lie(lie_id).get("false_statement", "...")), "revealed": []}
	if intent == "accuse_direct":
		var denial := _pick(npc_id + ":accuse_direct", _npc_lines(npc_id, "accuse_direct"))
		if denial != "" and denial != "{lie}":
			return {"say": denial, "revealed": []}
	for fid in e.allowed_facts(npc_id):
		if fid not in e.unlocked_facts:
			if e.learn_fact(npc_id, fid):
				for f: Dictionary in e.case_data.get("facts", []):
					if f["id"] == fid:
						# fact text is narrator voice; "fact_lines" is the NPC saying it themselves
						var own := str(data.get("fact_lines", {}).get(npc_id, {}).get(fid, ""))
						return {"say": pre + (own if own != "" else str(f["text"])), "revealed": [fid]}
	# V13.3: "nothing more" reads as a dead end when the NPC still holds something locked; say "come back".
	var bank_key := "locked" if _holds_more(npc_id, e) else "exhausted"
	var last: Dictionary = data.get(bank_key, {})
	return {"say": str(last.get(npc_id, "ماعنديش حاجة تانية أقولها.")), "revealed": []}


## True while this NPC has testimony or a fact the player has not received yet.
func _holds_more(npc_id: String, e: CaseEngine) -> bool:
	for cl: Dictionary in e.case_data.get("clues", []):
		if cl.get("source", "") == "npc" and cl.get("location_or_npc", "") == npc_id:
			if cl["id"] not in e.owned_clues:
				return true
	for fid in e.get_npc(npc_id).get("knows", []):
		if fid not in e.unlocked_facts:
			return true
	return false
