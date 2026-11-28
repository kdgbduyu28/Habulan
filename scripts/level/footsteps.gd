class_name Footsteps
extends RefCounted
## Footstep cadence: the hero's `step` sound plays at most every RUN_GAP s while running and
## every WALK_GAP s while walking. Pure, so the timing has a unit test.

const RUN_GAP := 0.32
const WALK_GAP := 0.45


## True when `t_since` seconds since the last step are enough for the next one.
static func due(t_since: float, running: bool) -> bool:
	return t_since >= (RUN_GAP if running else WALK_GAP) - 0.0001
