class_name WorldMap
extends RefCounted
## Pure data model of an era's connected locations (V2.2). No nodes, fully unit-testable.
## Source: era JSON "map": {grid, start, slots, locations[], schedule{npc: {slot: location}}}.

const DEFAULT_SLOTS: Array = ["dawn", "morning", "noon", "afternoon", "dusk"]
const SLOT_AR: Dictionary = {
	"dawn": "الفجر", "morning": "الصبح", "noon": "الضهر", "afternoon": "العصر", "dusk": "الغروب",
}

var grid: int = 12
var start: String = ""
var slots: Array = DEFAULT_SLOTS.duplicate()
var locations: Dictionary = {}  # id -> Dictionary (raw location data)
var order: Array[String] = []
var schedule: Dictionary = {}  # npc_id -> {slot -> location id, "default" -> id}


static func from_era(era: Dictionary) -> WorldMap:
	var w := WorldMap.new()
	var m: Dictionary = era.get("map", {})
	w.grid = int(m.get("grid", 12))
	w.slots = m.get("slots", DEFAULT_SLOTS.duplicate())
	w.schedule = m.get("schedule", {})
	for loc: Dictionary in m.get("locations", []):
		w.locations[str(loc["id"])] = loc
		w.order.append(str(loc["id"]))
	w.start = str(m.get("start", w.order[0] if not w.order.is_empty() else ""))
	return w


func has_location(id: String) -> bool:
	return locations.has(id)


func location(id: String) -> Dictionary:
	return locations.get(id, {})


func name_ar(id: String) -> String:
	return str(location(id).get("name_ar", id))


func slot_name(slot_index: int) -> String:
	return str(slots[posmod(slot_index, slots.size())])


func slot_label(slot_index: int) -> String:
	var s := slot_name(slot_index)
	return str(SLOT_AR.get(s, s))


## Location ids reachable by one exit from `id`.
func neighbors(id: String) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in location(id).get("exits", []):
		var to := str(e["to"])
		if to not in out:
			out.append(to)
	return out


## Where an NPC stands during a slot ("" if the NPC is not on this map).
func npc_location(npc_id: String, slot_index: int) -> String:
	var sched: Dictionary = schedule.get(npc_id, {})
	var s := slot_name(slot_index)
	if sched.has(s):
		return str(sched[s])
	return str(sched.get("default", ""))


## NPC ids standing in `loc_id` during the slot.
func npcs_at(loc_id: String, slot_index: int) -> Array[String]:
	var out: Array[String] = []
	for npc_id: String in schedule:
		if npc_location(npc_id, slot_index) == loc_id:
			out.append(npc_id)
	return out


## Cell where an NPC stands in a location (npc_cells of the location).
func npc_cell(loc_id: String, npc_id: String) -> Vector2i:
	var c: Array = location(loc_id).get("npc_cells", {}).get(npc_id, [0, 0])
	return Vector2i(int(c[0]), int(c[1]))


## Location holding an object, "" if none.
func object_location(object_id: String) -> String:
	for id: String in order:
		if location(id).get("object_cells", {}).has(object_id):
			return id
	return ""
