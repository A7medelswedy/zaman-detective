class_name WorldChanges
extends RefCounted
## V2.3: the world reacts to echoes (flags from earlier eras) and to solved cases.
## Source of truth: era yaml `world_changes: [{when, location, kind: prop|sign, cell, scale, color, text}]`.
## Pure functions, no scene access, so the rules stay deterministic and testable.


## Flags that exist right now: echo flags + "solved:<era>" for every portal fragment already won.
static func current_flags() -> Array[String]:
	var out: Array[String] = GameState.timeline_manager.get_flags()
	for era: String in GameState.fragments:
		var f := "solved:%s" % era
		if f not in out:
			out.append(f)
	return out


## Changes of `era_data` that are active for `flags` and apply at `location`.
static func active(era_data: Dictionary, location: String, flags: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in era_data.get("world_changes", []):
		if str(c.get("location", "")) == location and str(c.get("when", "")) in flags:
			out.append(c)
	return out
