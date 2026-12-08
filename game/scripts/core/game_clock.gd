class_name GameClock
extends RefCounted
## V3.1: pure game clock (no nodes). Time is in minutes since midnight of day 1.
## Actions cost time; the schedule slot (dawn..dusk) and day/night tint derive from it;
## a deadline event fires once when the time passes `deadline_at`.
## Source: era JSON map.clock {start, slot_starts, costs{travel,talk,examine,confront}, deadline{at,text_ar,flag}}.

const DEFAULT_COSTS: Dictionary = {"travel": 30, "talk": 10, "examine": 10, "confront": 15}
const DEFAULT_SLOT_STARTS: Array = [360, 480, 660, 810, 960]  # dawn 06:00, morning 08:00, noon 11:00, afternoon 13:30, dusk 16:00

var start: int = 360
var minutes: int = 360
var slot_starts: Array = DEFAULT_SLOT_STARTS.duplicate()
var costs: Dictionary = DEFAULT_COSTS.duplicate()
var deadline_at: int = -1  # -1 = no deadline
var deadline_text: String = ""
var deadline_flag: String = ""
var deadline_fired: bool = false


static func from_map(m: Dictionary) -> GameClock:
	var c := GameClock.new()
	var d: Dictionary = m.get("clock", {})
	c.start = int(d.get("start", 360))
	c.minutes = c.start
	c.slot_starts = d.get("slot_starts", DEFAULT_SLOT_STARTS.duplicate())
	c.costs = DEFAULT_COSTS.duplicate()
	c.costs.merge(d.get("costs", {}), true)
	var dl: Dictionary = d.get("deadline", {})
	if not dl.is_empty():
		c.deadline_at = int(dl.get("at", -1))
		c.deadline_text = str(dl.get("text_ar", ""))
		c.deadline_flag = str(dl.get("flag", ""))
	return c


## Spend the time an action costs. Returns true exactly once: when this call crosses the deadline.
func spend(kind: String, scale: float = 1.0) -> bool:
	return spend_minutes(roundi(float(costs.get(kind, 0)) * scale))


## Spend raw minutes (hints). Same once-only deadline rule.
func spend_minutes(m: int) -> bool:
	minutes += m
	if deadline_at >= 0 and not deadline_fired and minutes >= deadline_at:
		deadline_fired = true
		return true
	return false


## Index into the era's schedule slots (never goes back, stays on the last slot at night).
func slot_index() -> int:
	var idx := 0
	for i in slot_starts.size():
		if minutes >= int(slot_starts[i]):
			idx = i
	return idx


func time_left() -> int:
	return deadline_at - minutes if deadline_at >= 0 else -1


func day() -> int:
	return minutes / 1440 + 1


func is_night() -> bool:
	var h := (minutes % 1440) / 60
	return h >= 19 or h < 5


## 0..1 position in the 24h day for Atmosphere.set_time_of_day.
func time_of_day() -> float:
	return float(minutes % 1440) / 1440.0


func clock_text() -> String:
	var m := minutes % 1440
	return "%02d:%02d" % [m / 60, m % 60]
