class_name NpcBrain
extends RefCounted
## V16.2 "LLM proposes, code disposes": the NPC brain is pure deterministic code.
## (a) per-NPC memory (what the player asked, showed, accused, how polite or rude), built here and
##     sent to the prompt as a few short lines; (b) trust and fear meters changed by fixed rules, which
##     lock (hostile = no facts this turn) or unlock (content trust>=N conditions, hints) what the NPC
##     may reveal; (c) the small actions a model may propose, validated against ids computed here;
##     (d) the stuck detector that picks the least-explored lead. Online and offline use the same rules.
## Rules and numbers: docs/NPC_BRAIN.md.

const ACTIONS: Array[String] = ["offer_hint", "show_nervous", "refuse", "point_to_clue_id"]
const TRUST_MIN := -5  # trust delta added by the brain, relative to the content baseline
const TRUST_MAX := 10
const FEAR_MAX := 10
const HOSTILE_AT := -3  # relative trust at or below: the NPC clams up (no facts this turn)
const WARM_AT := 2  # relative trust at or above: hints and pointing are allowed
const AFRAID_AT := 5
const MAX_HINTS_PER_NPC := 3
const STUCK_SEC := 90.0  # no new clue, lie or fact for this long = stuck
const NUDGE_EVERY_SEC := 90.0
const MEMORY_LINES := 6

## intent -> [trust change, fear change]
const INTENT_RULES := {
	"threaten": [-2, 2],
	"accuse_direct": [-1, 1],
	"injection": [-1, 0],
	"reassure": [1, -1],
	"modern_word": [0, 1],
	"show_phone": [0, 1],
}
const RUDE_WORDS: Array[String] = ["حمار", "غبي", "اخرس", "اسكت", "كداب", "كذاب", "تافه", "يلعن", "حرامي"]
const POLITE_WORDS: Array[String] = ["لو سمحت", "من فضلك", "شكرا", "متشكر", "معلش", "اسف", "بعد اذنك", "حضرتك"]
const INTENT_AR := {
	"ask_about_crime": "الجريمة",
	"ask_alibi": "مكانه وقت الحادثة",
	"ask_about_object": "الحاجة المسروقة",
	"accuse_direct": "اتهام مباشر",
	"smalltalk": "كلام عادي",
}

const SHOWN_AR := {"phone": "حجر غريب بينوّر في إيده"}

var memory: Dictionary = {}  # npc_id -> Dictionary (see _mem)
var fear: Dictionary = {}  # npc_id -> int
var trust_delta: Dictionary = {}  # npc_id -> int, what the brain added to engine.trust
var last_npc: String = ""
var last_progress_sec: float = -1.0
var last_nudge_sec: float = -1.0


static func now_sec() -> float:
	return Time.get_ticks_msec() / 1000.0


func _mem(npc_id: String) -> Dictionary:
	if not memory.has(npc_id):
		memory[npc_id] = {
			"turns": 0, "visits": 0, "intents": {}, "recent": [], "shown": [], "accused": 0,
			"caught": [], "polite": 0, "rude": 0, "last_polite_turn": -10, "greeted_visit": -1,
			"calm_streak": 0, "hints": 0, "pointed": [],
		}
	return memory[npc_id]


# ---------------------------------------------------------------- meters

func _baseline(npc_id: String, e: CaseEngine) -> int:
	return int(e.get_npc(npc_id).get("trust", 0))


func rel_trust(npc_id: String, e: CaseEngine) -> int:
	return int(e.trust.get(npc_id, _baseline(npc_id, e))) - _baseline(npc_id, e)


func fear_of(npc_id: String) -> int:
	return int(fear.get(npc_id, 0))


## Trust lives in engine.trust (so content "trust>=N" conditions see it); the brain remembers its own share.
func change_trust(npc_id: String, e: CaseEngine, dt: int) -> void:
	var old := int(trust_delta.get(npc_id, 0))
	var nd := clampi(old + dt, TRUST_MIN, TRUST_MAX)
	trust_delta[npc_id] = nd
	e.trust[npc_id] = int(e.trust.get(npc_id, _baseline(npc_id, e))) + (nd - old)


func change_fear(npc_id: String, df: int) -> void:
	fear[npc_id] = clampi(fear_of(npc_id) + df, 0, FEAR_MAX)


## After CaseEngine.load_era resets trust to the content values, put the brain's share back.
func reapply(e: CaseEngine) -> void:
	for npc_id: String in trust_delta:
		if e.trust.has(npc_id):
			e.trust[npc_id] = int(e.trust[npc_id]) + int(trust_delta[npc_id])


func stance(npc_id: String, e: CaseEngine) -> String:
	var t := rel_trust(npc_id, e)
	if t <= HOSTILE_AT:
		return "hostile"
	if fear_of(npc_id) >= AFRAID_AT:
		return "afraid"
	if t >= WARM_AT:
		return "warm"
	return "neutral"


func meters(npc_id: String, e: CaseEngine) -> Dictionary:
	return {"trust": rel_trust(npc_id, e), "fear": fear_of(npc_id), "stance": stance(npc_id, e)}


# ---------------------------------------------------------------- rules

static func _has_word(norm_text: String, words: Array[String]) -> bool:
	for w in words:
		if IntentMatcher.normalize(w) in norm_text:
			return true
	return false


## One player turn. Deterministic: same text + intent + state -> same meters.
func observe_turn(npc_id: String, text: String, intent: String, e: CaseEngine) -> void:
	var m := _mem(npc_id)
	var was_hostile := stance(npc_id, e) == "hostile"
	if npc_id != last_npc:
		m["visits"] = int(m["visits"]) + 1
	last_npc = npc_id
	m["turns"] = int(m["turns"]) + 1
	var turn := int(m["turns"])
	var counts: Dictionary = m["intents"]
	counts[intent] = int(counts.get(intent, 0)) + 1
	var recent: Array = m["recent"]
	recent.append(intent)
	if recent.size() > 4:
		recent.pop_front()
	var norm := IntentMatcher.normalize(text)
	var dt := 0
	var df := 0
	var rule: Array = INTENT_RULES.get(intent, [0, 0])
	dt += int(rule[0])
	df += int(rule[1])
	var rude := intent == "threaten" or _has_word(norm, RUDE_WORDS)
	if rude and intent != "threaten":
		dt -= 2
		df += 1
	if rude:
		m["rude"] = int(m["rude"]) + 1
	if intent == "accuse_direct":
		m["accused"] = int(m["accused"]) + 1
	if intent == "greet" and int(m["greeted_visit"]) != int(m["visits"]):
		m["greeted_visit"] = m["visits"]
		dt += 1
	if not rude and _has_word(norm, POLITE_WORDS) and turn - int(m["last_polite_turn"]) >= 3:
		m["last_polite_turn"] = turn
		m["polite"] = int(m["polite"]) + 1
		dt += 1
	# asking the same question again and again annoys people
	if intent.begins_with("ask_") and recent.size() >= 3 and recent.slice(-3).count(intent) == 3:
		dt -= 1
	# a hostile NPC cools down by one step on every turn that is not rude: nobody stays locked forever
	if was_hostile and not rude:
		dt += 1
	if df > 0:
		m["calm_streak"] = 0
	else:
		m["calm_streak"] = int(m["calm_streak"]) + 1
		if int(m["calm_streak"]) % 3 == 0:
			df -= 1
	change_trust(npc_id, e, dt)
	change_fear(npc_id, df)


func on_shown(npc_id: String, item_id: String, e: CaseEngine) -> void:
	var shown: Array = _mem(npc_id)["shown"]
	if item_id not in shown:
		shown.append(item_id)
	change_fear(npc_id, 1)
	change_trust(npc_id, e, 0)


## Confront result (Confront.attempt): caught in a lie = more fear; a wrong confrontation = less trust.
func on_confront(npc_id: String, lie_id: String, ok: bool, e: CaseEngine) -> void:
	if npc_id == "":
		return
	if ok:
		var caught: Array = _mem(npc_id)["caught"]
		if lie_id not in caught:
			caught.append(lie_id)
		change_fear(npc_id, 2)
	else:
		change_trust(npc_id, e, -1)


## Final accusation (Accuse.attempt): a wrong accusation hurts that NPC's trust a lot.
func on_accused(npc_id: String, correct: bool, e: CaseEngine) -> void:
	var m := _mem(npc_id)
	m["accused"] = int(m["accused"]) + 1
	if not correct:
		change_trust(npc_id, e, -3)


func note_progress(now: float = -1.0) -> void:
	last_progress_sec = now if now >= 0.0 else now_sec()


# ---------------------------------------------------------------- the reveal gate

## The only facts the model (or the bank) may use this turn: the content conditions, then the meter lock.
## It can only REMOVE facts from CaseEngine.allowed_facts, never add one.
func allowed_facts(npc_id: String, e: CaseEngine) -> Array[String]:
	if stance(npc_id, e) == "hostile":
		return [] as Array[String]
	return e.allowed_facts(npc_id)


# ---------------------------------------------------------------- memory for the prompt

func memory_lines(npc_id: String, e: CaseEngine) -> Array[String]:
	var m := _mem(npc_id)
	var out: Array[String] = []
	if int(m["visits"]) > 1:
		out.append("اللاعب رجعلك تاني (زيارة رقم %d)." % int(m["visits"]))
	var topics: Array[String] = []
	var counts: Dictionary = m["intents"]
	for intent: String in counts:
		var label := _intent_label(intent, e)
		if label == "":
			continue
		var n := int(counts[intent])
		topics.append(label if n == 1 else "%s (%d مرات)" % [label, n])
	if not topics.is_empty():
		out.append("سألك قبل كده عن: %s." % "، ".join(topics.slice(0, 4)))
	if not (m["shown"] as Array).is_empty():
		var names: Array[String] = []
		for item_id in m["shown"]:  # never a Latin id in the prompt, never a modern word in an old era
			names.append(str(SHOWN_AR.get(str(item_id), "حاجة غريبة")))
		out.append("وراك: %s." % "، ".join(names))
	if int(m["accused"]) > 0:
		out.append("اتهمك %d مرة." % int(m["accused"]))
	for lid in m["caught"]:
		out.append("كشف كدبتك: %s" % str(e.get_lie(str(lid)).get("false_statement", "")).substr(0, 80))
	if int(m["rude"]) > 0:
		out.append("كان قليل الذوق معاك %d مرة." % int(m["rude"]))
	elif int(m["polite"]) > 0:
		out.append("كان مؤدب معاك.")
	return out.slice(0, MEMORY_LINES)


func _intent_label(intent: String, e: CaseEngine) -> String:
	if INTENT_AR.has(intent):
		return str(INTENT_AR[intent])
	if intent.begins_with("ask_about_"):
		var who := e.get_npc(intent.trim_prefix("ask_about_"))
		if not who.is_empty():
			return "%s" % str(who.get("name", ""))
	return ""


# ---------------------------------------------------------------- actions

## Action tokens the model may propose now: "refuse", "show_nervous", "offer_hint", "point_to_clue_id:<id>".
func allowed_actions(npc_id: String, e: CaseEngine) -> Array[String]:
	var out: Array[String] = ["refuse"]
	for lid in e.get_npc(npc_id).get("lies", []):
		if str(lid) not in e.broken_lies:
			out.append("show_nervous")
			break
	if stance(npc_id, e) != "warm":
		return out
	if int(_mem(npc_id)["hints"]) < MAX_HINTS_PER_NPC:
		out.append("offer_hint")
	for cl: Dictionary in e.case_data.get("clues", []):
		var cid := str(cl.get("id", ""))
		if str(cl.get("source", "")) == "object" and cid not in e.owned_clues and e.clue_available(cid):
			out.append("point_to_clue_id:%s" % cid)
	return out


## Returns {type, id} when the proposal is allowed right now, else {} (the proposal is dropped).
func validate_action(action: Variant, npc_id: String, e: CaseEngine) -> Dictionary:
	if not (action is Dictionary):
		return {}
	var kind := str(action.get("type", ""))
	if kind not in ACTIONS:
		return {}
	var id := str(action.get("id", "")) if kind == "point_to_clue_id" else ""
	var token := "%s:%s" % [kind, id] if kind == "point_to_clue_id" else kind
	if token not in allowed_actions(npc_id, e):
		return {}
	return {"type": kind, "id": id}


## What code does with an accepted action. The text added here is code-owned (clue place, chosen lead).
func apply_action(action: Dictionary, npc_id: String, e: CaseEngine, res: Dictionary) -> void:
	match str(action.get("type", "")):
		"refuse":
			res["mood"] = "angry"
		"show_nervous":
			res["mood"] = "nervous"
		"offer_hint":
			var m := _mem(npc_id)
			m["hints"] = int(m["hints"]) + 1
			var lead := least_explored_lead(e)
			if lead.get("text", "") != "":
				res["hint"] = lead["text"]
		"point_to_clue_id":
			var cid := str(action.get("id", ""))
			var pointed: Array = _mem(npc_id)["pointed"]
			if cid not in pointed:
				pointed.append(cid)
			var obj := _object_for_clue(e, cid)
			if not obj.is_empty():
				res["hint"] = "بيشاور ناحية «%s»." % str(obj.get("name_ar", obj.get("id", "")))
	res["action"] = action


## Offline: the brain proposes the same kinds of actions by fixed rules, then they go through the same check.
func offline_action(npc_id: String, intent: String, e: CaseEngine) -> Dictionary:
	var s := stance(npc_id, e)
	var proposal := {}
	if s == "hostile":
		proposal = {"type": "refuse"}
	elif s == "afraid" or (fear_of(npc_id) >= 2 and intent in ["accuse_direct", "ask_alibi"]):
		proposal = {"type": "show_nervous"}
	elif s == "warm" and intent in ["ask_about_crime", "reassure", "smalltalk"]:
		proposal = {"type": "offer_hint"}
	return validate_action(proposal, npc_id, e)


func _object_for_clue(e: CaseEngine, cid: String) -> Dictionary:
	for o: Dictionary in e.objects:
		if str(o.get("gives_clue", "")) == cid:
			return o
	var loc := str(e.get_clue(cid).get("location_or_npc", ""))
	return e.get_object(loc)


# ---------------------------------------------------------------- adaptive hints

## The lead the player has explored least, chosen by code. Never says who did it.
## {kind: confront|npc_clue|talk|examine|general, target, text}
func least_explored_lead(e: CaseEngine) -> Dictionary:
	var c := e.case_data
	if c.is_empty() or e.solved:
		return {}
	for cid in e.owned_clues:
		for lid in e.get_clue(cid).get("contradicts", []):
			if str(lid) not in e.broken_lies:
				var liar := e.get_npc(str(e.get_lie(str(lid)).get("npc_id", "")))
				return {
					"kind": "confront", "target": str(lid),
					"text": "معايا «%s»... وكلام %s مش راكب عليه. أواجهه؟" % [e.get_clue(cid).get("text", cid), liar.get("name", "")],
				}
	var best := {}
	var best_turns := 1 << 30
	for cl: Dictionary in c.get("clues", []):
		var cid := str(cl.get("id", ""))
		if str(cl.get("source", "")) != "npc" or cid in e.owned_clues or not e.clue_available(cid):
			continue
		var who := str(cl.get("location_or_npc", ""))
		var turns := int(_mem(who)["turns"]) if memory.has(who) else 0
		if turns < best_turns:
			best_turns = turns
			best = {"kind": "npc_clue", "target": who, "text": "حاسس إن %s لسه عنده كلام ما قالوش." % e.get_npc(who).get("name", who)}
	if not best.is_empty():
		return best
	for npc: Dictionary in c.get("npcs", []):
		var id := str(npc.get("id", ""))
		if not memory.has(id) or int(memory[id]["turns"]) == 0:
			return {"kind": "talk", "target": id, "text": "لسه ما اتكلمتش مع %s خالص." % npc.get("name", id)}
	for cl: Dictionary in c.get("clues", []):
		var cid := str(cl.get("id", ""))
		if str(cl.get("source", "")) == "object" and cid not in e.owned_clues and e.clue_available(cid):
			var obj := _object_for_clue(e, cid)
			var name := str(obj.get("name_ar", "")) if not obj.is_empty() else ""
			if name != "":
				return {"kind": "examine", "target": cid, "text": "«%s»... ما بصّيتش عليه كويس." % name}
	return {"kind": "general", "target": "", "text": Hints.next_hint(e)}


## Called every few seconds by the scene: a nudge text when the player has been stuck, else "".
func stuck_nudge(e: CaseEngine, now: float = -1.0) -> String:
	var t := now if now >= 0.0 else now_sec()
	if e.case_data.is_empty() or e.solved:
		return ""
	if last_progress_sec < 0.0:
		last_progress_sec = t
		return ""
	if t - last_progress_sec < STUCK_SEC:
		return ""
	if last_nudge_sec >= 0.0 and t - last_nudge_sec < NUDGE_EVERY_SEC:
		return ""
	last_nudge_sec = t
	return str(least_explored_lead(e).get("text", ""))


# ---------------------------------------------------------------- save

func to_dict() -> Dictionary:
	return {"memory": memory, "fear": fear, "trust_delta": trust_delta}


func from_dict(d: Dictionary) -> void:
	memory = SaveSafe.dict_map(d.get("memory", {}))  # V17.4: damaged saves load the sane part
	fear = SaveSafe.num_map(d.get("fear", {}))
	trust_delta = SaveSafe.num_map(d.get("trust_delta", {}))
