class_name SaveSafe
extends RefCounted
## V17.4: readers for values that come from a save file a player (or a crash mid-write) may have damaged.
## Each returns the expected type, keeping only the sane part, so loading never raises a script error.


## Parses a user file; null when it is not valid JSON (quietly: JSON.parse_string logs an engine error).
static func parse(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


static func arr(v: Variant) -> Array:
	return v if v is Array else []


static func dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## Array of strings only (ids): other entries are dropped.
static func strs(v: Variant) -> Array:
	return arr(v).filter(func(x: Variant) -> bool: return x is String)


static func dicts(v: Variant) -> Array:
	return arr(v).filter(func(x: Variant) -> bool: return x is Dictionary)


static func num(v: Variant, default: float = 0.0) -> float:
	return float(v) if (v is int or v is float) else default


## Dictionary whose values are numbers only (npc_id -> int meters, tool -> uses): other entries are dropped.
static func num_map(v: Variant) -> Dictionary:
	var out := {}
	var d := dict(v)
	for k: Variant in d:
		if k is String and (d[k] is int or d[k] is float):
			out[k] = d[k]
	return out


## Dictionary whose values are dictionaries (npc_id -> memory record).
static func dict_map(v: Variant) -> Dictionary:
	var out := {}
	var d := dict(v)
	for k: Variant in d:
		if k is String and d[k] is Dictionary:
			out[k] = (d[k] as Dictionary).duplicate(true)
	return out


## Dictionary of string -> string (mini game id -> "won").
static func str_map(v: Variant) -> Dictionary:
	var out := {}
	var d := dict(v)
	for k: Variant in d:
		if k is String and d[k] is String:
			out[k] = d[k]
	return out
