class_name Prefs
extends RefCounted
## V4.3: player preferences (difficulty, text size, tutorial) saved apart from the run in user://prefs.json.

const PATH := "user://prefs.json"
const DIFFICULTIES: Array[String] = ["story", "detective", "hard"]
const DIFFICULTY_NAMES: Dictionary = {"story": "قصة", "detective": "محقق", "hard": "صعب"}
## hint_cost: game minutes per hint. clock_scale: multiplier on every action's time cost.
const DIFFICULTY_RULES: Dictionary = {
	"story": {"hint_cost": 0, "clock_scale": 0.5},
	"detective": {"hint_cost": 15, "clock_scale": 1.0},
	"hard": {"hint_cost": 40, "clock_scale": 1.5},
}
const TEXT_SCALES: Array[float] = [1.0, 1.25, 1.5]

var difficulty: String = "detective"
var text_scale: float = 1.0
var tutorial_done: bool = false
var tutorial_enabled: bool = true
var voice_replies: bool = true  # V17.3: speak free-form NPC replies (Settings)
var guard_inspector: bool = false  # V16.1 "عين الحارس": off for normal players (F2 or Settings)


func rules() -> Dictionary:
	return DIFFICULTY_RULES[difficulty]


func set_difficulty(d: String) -> bool:
	if d not in DIFFICULTIES:
		return false
	difficulty = d
	return true


func set_text_scale(s: float) -> void:
	text_scale = clampf(s, TEXT_SCALES[0], TEXT_SCALES[-1])


func to_dict() -> Dictionary:
	return {"difficulty": difficulty, "text_scale": text_scale, "tutorial_done": tutorial_done, "tutorial_enabled": tutorial_enabled, "guard_inspector": guard_inspector, "voice_replies": voice_replies}


func from_dict(d: Dictionary) -> void:  # V17.4: wrong types in a damaged file fall back to defaults
	set_difficulty(str(d.get("difficulty", "detective")))
	var ts: Variant = d.get("text_scale", 1.0)
	set_text_scale(float(ts) if (ts is float or ts is int) else 1.0)
	tutorial_done = _flag(d, "tutorial_done", false)
	tutorial_enabled = _flag(d, "tutorial_enabled", true)
	guard_inspector = _flag(d, "guard_inspector", false)
	voice_replies = _flag(d, "voice_replies", true)


static func _flag(d: Dictionary, key: String, default: bool) -> bool:
	var v: Variant = d.get(key, default)
	return v if v is bool else default


func save(path: String = PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(to_dict()))


func load_from(path: String = PATH) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = SaveSafe.parse(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		from_dict(parsed)
