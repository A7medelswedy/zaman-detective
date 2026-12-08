class_name MetaPlot
extends RefCounted
## V3.6 meta-plot "The Forger": acts, Forger traces, finale gate and endings.
## Pure data + deterministic code (like Accuse/Confront). Text comes from data/meta.json.

const PATH := "res://data/meta.json"

var data: Dictionary = {}


func _init(path: String = PATH) -> void:
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			data = parsed


func is_loaded() -> bool:
	return not data.is_empty()


func act(era_id: String) -> Dictionary:
	for a: Dictionary in data.get("acts", []):
		if a.get("id", "") == era_id:
			return a
	return {}


func act_number(era_id: String) -> int:
	return int(act(era_id).get("act", 0))


## The Forger trace revealed by solving this era's case ({} if unknown).
func trace_for(era_id: String) -> Dictionary:
	return act(era_id).get("trace", {})


## V19: the era whose Forger trace sits in this object ("" if none). Traces are found by hand.
func trace_era_for_object(object_id: String) -> String:
	for a: Dictionary in data.get("acts", []):
		if str((a.get("trace", {}) as Dictionary).get("object_id", "")) == object_id and object_id != "":
			return str(a.get("id", ""))
	return ""


## Archivist lines shown in the hub. `fragments` = solved eras so far (0..3).
func hub_lines(fragments: int) -> Array:
	var acts: Array = data.get("acts", [])
	var out: Array = []
	if fragments >= int(data.get("fragments_needed", 3)):
		return data.get("finale", {}).get("hub_lines", []).duplicate()
	if fragments > 0 and fragments - 1 < acts.size():
		out.append_array(acts[fragments - 1].get("hub_after", []))
	if fragments < acts.size():
		out.append_array(acts[fragments].get("hub_before", []))
	return out


## Inner-voice line for an act moment: "arrival", "trace" or "solved".
func inner_voice(era_id: String, moment: String) -> String:
	return str(act(era_id).get("inner_voice", {}).get(moment, ""))


## Mercy score from echo flags (weights are data).
func mercy_score(flags: Array) -> int:
	var weights: Dictionary = data.get("mercy", {}).get("weights", {})
	var prefixes: Dictionary = data.get("mercy", {}).get("prefix_weights", {})
	var total := 0
	for f in flags:
		var fs := str(f)
		if weights.has(fs):
			total += int(weights[fs])
			continue
		for p: String in prefixes:   # V19: e.g. every solved side case ("side_...") counts once
			if fs.begins_with(p):
				total += int(prefixes[p])
				break
	return total


## V19: the sentencing decision for this era's main case ({} when the era has none).
func decision(era_id: String) -> Dictionary:
	return data.get("mercy", {}).get("decisions", {}).get(era_id, {})


func finale_ready(fragments: Array, traces: Array) -> bool:
	var need := int(data.get("fragments_needed", 3))
	return need > 0 and fragments.size() >= need and traces.size() >= need


## Finale choices with an `available` flag computed from mercy.
func finale_choices(mercy: int) -> Array:
	var out: Array = []
	for c: Dictionary in data.get("finale", {}).get("choices", []):
		var d := c.duplicate()
		# A choice without a requirement is always open: mercy can go negative, and the finale must never lock shut.
		d["available"] = not c.has("requires_mercy") or mercy >= int(c["requires_mercy"])
		out.append(d)
	return out


## Ending id for a choice, or "" if the choice is unknown or locked by mercy.
func ending_for(choice_id: String, mercy: int) -> String:
	for c: Dictionary in finale_choices(mercy):
		if c.get("id", "") == choice_id and c["available"]:
			return str(c.get("ending", ""))
	return ""


func ending(ending_id: String) -> Dictionary:
	return data.get("endings", {}).get(ending_id, {})


## V19 finale mirror: one Forger line chosen from the player's own flags (first matching
## `when` wins, else "default"), plus a deadline line when deadlines were missed.
func mirror_line(flags: Array) -> String:
	var fin: Dictionary = data.get("finale", {})
	var line := ""
	var fallback := ""
	for m: Dictionary in fin.get("mirrors", []):
		var w := str(m.get("when", ""))
		if w == "default":
			fallback = str(m.get("text_ar", ""))
		elif line == "" and flags.has(w):
			line = str(m.get("text_ar", ""))
	if line == "":
		line = fallback
	var missed := 0
	for f in flags:
		if str(f).ends_with(":deadline_missed"):
			missed += 1
	var dl := str(fin.get("mirror_deadline_ar", ""))
	if missed > 0 and dl.contains("%d"):
		line += " " + dl % missed
	return line


## V19: the "what links the three traces" question asked before the finale choice.
func link_question() -> Dictionary:
	return data.get("finale", {}).get("link_question", {})


## True when `option_id` is the correct link (code decides, never the LLM).
func link_correct(option_id: String) -> bool:
	for o: Dictionary in link_question().get("options", []):
		if str(o.get("id", "")) == option_id:
			return bool(o.get("correct", false))
	return false


func closing_line() -> String:
	return str(data.get("finale", {}).get("closing_ar", ""))
