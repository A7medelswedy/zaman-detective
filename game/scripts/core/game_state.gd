extends Node
## Autoload "GameState": global progress. Case logic lives in CaseEngine.

signal era_loaded(era_id: String)
signal era_changed(era_id: String)

const SAVE_PATH := "user://save.json"

var engine := CaseEngine.new()
var case_board := CaseBoard.new()  # V2: several cases per era
var current_era: String = ""
var fragments: Array[String] = []
var timeline: Array[Dictionary] = []  # {era, type, tags}
var offline_mode: bool = false  # forced by the Settings toggle
var online: bool = true  # false after a backend failure (auto offline)
var timeline_manager: Timeline = Timeline.new()
var visited_eras: Array[String] = []  # order of visited eras for inner voice
var world_map: WorldMap = WorldMap.new()  # connected locations of the current era (V2.2)
var location: String = ""  # current location id
var clock: GameClock = GameClock.new()  # V3.1: real game time; actions cost minutes
var deadline_missed: bool = false  # the era's deadline event has fired
var meta: MetaPlot = MetaPlot.new()  # V3.6 meta-plot data
var traces: Array[String] = []  # eras whose Forger trace was found
var minigames: MiniGames = MiniGames.new()  # V3.9
var items: ItemEngine = ItemEngine.for_era("")  # V3.7 persistent inventory
var evidence_board := EvidenceBoard.new()
var codex: Codex = Codex.new()  # V4.3
var rumors: Rumors = Rumors.new()  # V4.4
var smart: SmartQuestions = SmartQuestions.load_default()  # V20 typed-question bonus facts
var badges: Achievements = Achievements.new()  # V20 theme badges
var side_cases: SideCases = SideCases.new()
var prefs: Prefs = Prefs.new()  # V4.3 difficulty / text size / tutorial
var tutorial: Tutorial = Tutorial.new()
var ending_id: String = ""  # chosen ending ("" until the finale is played)
var brain: NpcBrain = NpcBrain.new()  # V16.2 per-NPC memory, trust/fear meters, actions, stuck hints


func _ready() -> void:
	for sig: Signal in [engine.clue_found, engine.lie_broken, engine.fact_unlocked]:
		sig.connect(func(_id: String) -> void: brain.note_progress())
	if DisplayServer.get_name() != "headless":  # tests stay deterministic
		prefs.load_from()
	tutorial.active = prefs.tutorial_enabled and not prefs.tutorial_done
	tutorial.finished.connect(func() -> void:
		prefs.tutorial_done = true
		if DisplayServer.get_name() != "headless":
			prefs.save())


## Schedule slot (dawn..dusk) derived from the clock.
var slot_index: int:
	get:
		return clock.slot_index()


## Spend game time for an action ("travel", "talk", "examine", "confront").
## Returns true when this action crossed the deadline (the consequence is applied here, once).
func spend_time(kind: String) -> bool:
	var fired := clock.spend(kind, float(prefs.rules()["clock_scale"]))
	return _after_spend(fired)


## Ask for a hint: costs game time by difficulty. Returns the hint text.
func use_hint() -> String:
	var cost := Hints.cost(prefs)
	if cost > 0:
		_after_spend(clock.spend_minutes(cost))
	return Hints.next_hint(engine)


func _after_spend(fired: bool) -> bool:
	if fired:
		deadline_missed = true
		if clock.deadline_flag != "":
			timeline_manager.add_flag(clock.deadline_flag)
		add_timeline_event("deadline_missed", [])
	return fired


## Move to an adjacent location; the trip costs time. False if not adjacent.
func travel_to(loc_id: String) -> bool:
	if loc_id not in world_map.neighbors(location):
		return false
	location = loc_id
	spend_time("travel")
	return true


func load_era(era_id: String) -> bool:
	var data := CaseEngine.load_era_file("res://data/eras/%s.json" % era_id)
	if data.is_empty():
		return false
	engine.load_era(data)
	brain.reapply(engine)  # the trust the player earned survives an era reload
	brain.note_progress()
	case_board.load_from_era(data)
	case_board.open_case(engine, case_board.main_id())
	current_era = era_id
	world_map = WorldMap.from_era(data)
	location = world_map.start
	if OS.has_environment("ZAMAN_DEBUG_CASE"):  # dev/QA only: jump straight to a case and place
		case_board.open_case(engine, OS.get_environment("ZAMAN_DEBUG_CASE"))
	if OS.has_environment("ZAMAN_DEBUG_LOC"):
		location = OS.get_environment("ZAMAN_DEBUG_LOC")
	clock = GameClock.from_map(data.get("map", {}))
	deadline_missed = false
	items.add_catalog(ItemEngine.load_file("res://data/items/%s.json" % era_id))

	# Track visited eras for inner voice context
	if era_id not in visited_eras:
		visited_eras.append(era_id)
	codex.unlock_era(era_id)

	# Apply echoes from previous eras
	var flags := timeline_manager.get_flags()
	var effects := timeline_manager.apply_echoes(era_id, flags)

	era_loaded.emit(era_id)
	era_changed.emit(era_id)
	return true


func add_timeline_event(type: String, tags: Array = []) -> void:
	timeline.append({"era": current_era, "type": type, "tags": tags})
	# Some event types add echo flags
	if type == "lie_broken" and tags.size() > 0:
		for tag in tags:
			# Accept both "echo:prehistoric:taught_fire" and "prehistoric:taught_fire"
			var flag: String = tag
			if flag.begins_with("echo:"):
				flag = flag.substr(5)  # Remove "echo:" prefix
			timeline_manager.add_flag(flag)
	elif type == "case_solved" and tags.size() > 0:
		for tag in tags:
			var flag: String = tag
			if flag.begins_with("echo:"):
				flag = flag.substr(5)
			timeline_manager.add_flag(flag)


func award_fragment(era_id: String) -> void:
	if era_id not in fragments:
		fragments.append(era_id)
	award_trace(era_id)


## V3.6: solving a case also reveals that era's Forger trace (if not found by hand already).
## V19: returns true when the trace is new, so the finder can announce it.
func award_trace(era_id: String) -> bool:
	if era_id not in traces and not meta.trace_for(era_id).is_empty():
		traces.append(era_id)
		return true
	return false


func mercy() -> int:
	return meta.mercy_score(timeline_manager.get_flags())


func finale_ready() -> bool:
	return meta.finale_ready(fragments, traces)


## V4.3 multi-slot saves: slot 1 keeps the legacy path, slots 2..N use save_N.json.
const MAX_SLOTS := 3


static func slot_path(slot: int) -> String:
	return SAVE_PATH if slot <= 1 else "user://save_%d.json" % slot


static func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Short Arabic label for a slot (used by the load UI).
static func slot_summary(slot: int) -> String:
	if not slot_exists(slot):
		return "خانة %d: فاضية" % slot
	var parsed = SaveSafe.parse(FileAccess.get_file_as_string(slot_path(slot)))
	var n := 0
	if parsed is Dictionary:
		n = SaveSafe.strs(parsed.get("fragments", [])).size()
	return "خانة %d: %d من 3 شظايا" % [slot, n]


func save_game(slot: int = 1) -> void:
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f:
		f.store_string(
			JSON.stringify(
				{
					"fragments": fragments,
						"traces": traces,
						"ending_id": ending_id,
						"items": items.to_dict(),
							"minigames": minigames.to_dict(),
						"board": evidence_board.to_dict(),
						"codex": codex.to_dict(),
						"rumors": rumors.to_dict(),
						"smart": smart.to_dict(),
						"badges": badges.to_dict(),
						"side_cases": side_cases.to_dict(),
						"case_board": case_board.to_dict(),
						"npc_brain": brain.to_dict(),
					"timeline": timeline,
					"offline_mode": offline_mode,
					"visited_eras": visited_eras,
					"echo_flags": timeline_manager.get_flags()
				}
			)
		)


func load_game(slot: int = 1) -> void:
	if not slot_exists(slot):
		return
	var parsed = SaveSafe.parse(FileAccess.get_file_as_string(slot_path(slot)))
	if parsed is Dictionary:  # V17.4: a corrupt or hand-edited save loads what is sane and ignores the rest
		fragments.assign(SaveSafe.strs(parsed.get("fragments", [])))
		traces.assign(SaveSafe.strs(parsed.get("traces", [])))
		ending_id = str(parsed.get("ending_id", ""))
		items.from_dict(SaveSafe.dict(parsed.get("items", {})))
		minigames.from_dict(SaveSafe.dict(parsed.get("minigames", {})))
		evidence_board.from_dict(SaveSafe.dict(parsed.get("board", {})))
		codex.from_dict(SaveSafe.dict(parsed.get("codex", {})))
		rumors.from_dict(SaveSafe.dict(parsed.get("rumors", {})))
		smart.from_dict(SaveSafe.dict(parsed.get("smart", {})))
		badges.from_dict(SaveSafe.dict(parsed.get("badges", {})))
		side_cases.from_dict(SaveSafe.dict(parsed.get("side_cases", {})))
		case_board.from_dict(SaveSafe.dict(parsed.get("case_board", {})))
		brain.from_dict(SaveSafe.dict(parsed.get("npc_brain", {})))
		timeline.assign(SaveSafe.dicts(parsed.get("timeline", [])))
		# V20: the offline toggle is a setting of this session, not of the save (a test before recording must not
		# make Continue silently offline)
		visited_eras.assign(SaveSafe.strs(parsed.get("visited_eras", [])))
		for flag in SaveSafe.strs(parsed.get("echo_flags", [])):
			timeline_manager.add_flag(flag)

