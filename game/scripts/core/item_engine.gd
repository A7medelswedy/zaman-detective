class_name ItemEngine
extends RefCounted
## V3.7 deterministic item system: inventory, acquisition (NPC trust / barter / hidden finds /
## combine / quest), tools with limited uses, Ring of Truth (coerced testimony), admissibility.
## The LLM may describe items but never decides what is found or admissible. Data: data/items/*.json.

const RING := "tool_ring_truth"
const RARITY_COLORS := {
	"common": Color("c8c8c8"), "uncommon": Color("5fd35f"), "rare": Color("5fa8ff"),
	"relic": Color("ffb347"), "forged": Color("c06060"),
}

var catalog: Dictionary = {}  # item id -> item dict
var currency: Dictionary = {}
var inventory: Array[String] = []
var uses_left: Dictionary = {}  # tool id -> remaining uses
var coins: int = 0
var coerced_npcs: Array[String] = []  # testimony taken with the Ring: inadmissible unless corroborated
var detected_forged: Array[String] = []


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func for_era(era_id: String, starting_coins: int = 5) -> ItemEngine:
	var e := ItemEngine.new()
	e.add_catalog(load_file("res://data/items/common.json"))
	e.add_catalog(load_file("res://data/items/%s.json" % era_id))
	e.coins = starting_coins
	return e


func add_catalog(doc: Dictionary) -> void:
	if doc.has("currency"):
		currency = doc["currency"]
	for it: Dictionary in doc.get("items", []):
		catalog[it["id"]] = it


func item(id: String) -> Dictionary:
	return catalog.get(id, {})


func has_item(id: String) -> bool:
	return inventory.has(id)


func rarity_color(id: String) -> Color:
	return RARITY_COLORS.get(item(id).get("rarity", "common"), Color.WHITE)


func _give(id: String) -> bool:
	if not catalog.has(id) or inventory.has(id):
		return false
	inventory.append(id)
	if item(id).get("type", "") == "tool":
		uses_left[id] = int(item(id).get("uses", 1))
	return true


# ---------------------------------------------------------------- acquisition

## Source dicts of `id` matching a kind (npc / trade / hidden / quest / combine).
func sources_of(id: String, kind: String = "") -> Array:
	var out: Array = []
	for s: Dictionary in item(id).get("sources", []):
		if kind == "" or s.get("kind", "") == kind:
			out.append(s)
	return out


## An NPC hands an item over once trust is high enough. Returns {ok, reason}.
func receive_from_npc(id: String, npc_id: String, trust: int) -> Dictionary:
	for s: Dictionary in sources_of(id, "npc"):
		if s.get("where", "") == npc_id:
			if trust < int(s.get("min_trust", 0)):
				return {"ok": false, "reason": "trust"}
			var given := _give(id)
			return {"ok": given, "reason": "" if given else "owned"}
	return {"ok": false, "reason": "no_source"}


func buy(id: String, npc_id: String) -> Dictionary:
	for s: Dictionary in sources_of(id, "trade"):
		if s.get("where", "") == npc_id:
			var price := int(s.get("price", 1))
			if coins < price:
				return {"ok": false, "reason": "coins"}
			if not _give(id):
				return {"ok": false, "reason": "owned"}
			coins -= price
			return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "no_source"}


func sell(id: String) -> int:
	if not inventory.has(id) or item(id).get("type", "") == "key":
		return 0
	var gain := maxi(1, int(item(id).get("value", 1)) / 2)
	inventory.erase(id)
	coins += gain
	return gain


## Hidden find on an object: needs the tool named by the source (consumes one use).
func search_hidden(id: String, object_id: String) -> Dictionary:
	for s: Dictionary in sources_of(id, "hidden"):
		if s.get("where", "") == object_id:
			var tool: String = s.get("needs_tool", "")
			if tool != "" and not use_tool(tool):
				return {"ok": false, "reason": "tool"}
			return {"ok": _give(id), "reason": ""}
	return {"ok": false, "reason": "no_source"}


## Item ids with a source of `kind` located at `where` (an object or NPC id).
func ids_at(kind: String, where: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in catalog:
		for s: Dictionary in sources_of(id, kind):
			if s.get("where", "") == where:
				out.append(id)
				break
	return out


## Auto-collect everything the player can find at an object (tool-gated finds consume a use).
## Returns the newly acquired item ids.
func collect_at_object(object_id: String) -> Array[String]:
	var got: Array[String] = []
	for id in ids_at("hidden", object_id):
		if not inventory.has(id) and search_hidden(id, object_id)["ok"]:
			got.append(id)
	return got


## Gifts an NPC hands over at the current trust. Returns the newly acquired item ids.
func collect_gifts(npc_id: String, trust: int) -> Array[String]:
	var got: Array[String] = []
	for id in ids_at("npc", npc_id):
		if receive_from_npc(id, npc_id, trust)["ok"]:
			got.append(id)
	return got


func grant_quest(id: String) -> bool:
	return _give(id)


## Combine two owned items using the recipe on either one. Returns the new id or "".
func combine(a: String, b: String) -> String:
	for pair: Array in [[a, b], [b, a]]:
		var comb: Dictionary = item(pair[0]).get("combine", {})
		if comb.get("with", "") == pair[1] and inventory.has(pair[0]) and inventory.has(pair[1]):
			var made: String = comb.get("makes", "")
			if _give(made):
				return made
	return ""


# ---------------------------------------------------------------- tools

func use_tool(id: String) -> bool:
	if not inventory.has(id) or int(uses_left.get(id, 0)) <= 0:
		return false
	uses_left[id] = int(uses_left[id]) - 1
	return true


## Ring of Truth: forces ONE honest answer; the testimony is marked coerced.
func use_ring(npc_id: String) -> bool:
	if not use_tool(RING):
		return false
	if not coerced_npcs.has(npc_id):
		coerced_npcs.append(npc_id)
	return true


# ---------------------------------------------------------------- evidence law

## Clue ids the player can hold through items (not forged / not detected as forged).
func clue_of(id: String) -> String:
	return str(item(id).get("grants_clue", ""))


## Admissibility of an item as court evidence: legit | coerced | forged | hearsay (data) plus
## runtime marks. Forged items stay inadmissible once detected.
func admissibility(id: String) -> String:
	var a: String = item(id).get("admissibility", "legit")
	if a == "forged" and not detected_forged.has(id):
		return "forged_undetected"
	return a


func examine(id: String, tool_id: String = "") -> Dictionary:
	var it := item(id)
	if it.is_empty():
		return {}
	var out := {"name_ar": it["name_ar"], "desc_ar": it["desc_ar"], "rarity": it["rarity"], "hidden": ""}
	if it.get("admissibility", "") == "forged" and tool_id != "" and use_tool(tool_id):
		if not detected_forged.has(id):
			detected_forged.append(id)
		out["hidden"] = "forged"
	return out


## A testimony clue from `npc_id` taken with the Ring is admissible only if corroborated
## by another owned, non-coerced clue linked to it.
func testimony_admissible(npc_id: String, corroborated: bool) -> bool:
	return not coerced_npcs.has(npc_id) or corroborated


# ---------------------------------------------------------------- save/load

func to_dict() -> Dictionary:
	return {"inventory": inventory.duplicate(), "uses": uses_left.duplicate(), "coins": coins,
		"coerced": coerced_npcs.duplicate(), "forged": detected_forged.duplicate()}


func from_dict(d: Dictionary) -> void:
	inventory.assign(SaveSafe.strs(d.get("inventory", [])))  # V17.4
	uses_left = SaveSafe.num_map(d.get("uses", {}))
	coins = int(SaveSafe.num(d.get("coins", 0)))
	coerced_npcs.assign(SaveSafe.strs(d.get("coerced", [])))
	detected_forged.assign(SaveSafe.strs(d.get("forged", [])))
