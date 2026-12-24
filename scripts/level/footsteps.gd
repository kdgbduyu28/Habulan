class_name Footsteps
extends RefCounted
## Footstep cadence: the hero's `step` sound plays at most every RUN_GAP s while running and
## every WALK_GAP s while walking. Pure, so the timing has a unit test.

const RUN_GAP := 0.32
const WALK_GAP := 0.45


## True when `t_since` seconds since the last step are enough for the next one.
static func due(t_since: float, running: bool) -> bool:
	return t_since >= (RUN_GAP if running else WALK_GAP) - 0.0001


## What is underfoot at `at`: "grass", "dirt", "wood" or "stone" (Audio's step_* sounds).
static func surface(l: LevelLayout, at: Vector3) -> String:
	if l == null:
		return "stone"
	var c := l.cell_at(floori(at.x / l.cell), floori(at.z / l.cell))
	if str(c.get("piece", "")) == "bridge":
		return "wood"
	match l.base_theme():
		"forest":
			return "dirt" if bool(c.get("path", false)) or str(c.get("piece", "")) == "ramp" else "grass"
		"burrow":
			return "stone" if l.mood == "crystal" else ("wood" if l.mood == "workshop" else "dirt")
	return "stone"


## How loud a step is, in dB, by ground speed.
static func loudness(speed: float, crawling: bool) -> float:
	return -14.0 if crawling else lerpf(-9.0, 0.0, clampf(speed / 7.0, 0.0, 1.0))
