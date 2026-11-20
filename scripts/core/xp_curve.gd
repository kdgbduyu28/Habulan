class_name XpCurve
extends RefCounted
## XP needed per level: 50 + 50 x level. Level 1 -> 2 takes 100, 19 -> 20 takes 1000.

const LEVEL_CAP := 20


static func xp_to_next(level: int) -> int:
	return 50 + 50 * level


## Adds `gained` XP. Returns Vector2i(new_level, leftover_xp). At the cap XP stays 0.
static func add(level: int, xp: int, gained: int) -> Vector2i:
	level = clampi(level, 1, LEVEL_CAP)
	if level >= LEVEL_CAP:
		return Vector2i(LEVEL_CAP, 0)
	xp += maxi(gained, 0)
	while level < LEVEL_CAP and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
	if level >= LEVEL_CAP:
		xp = 0
	return Vector2i(level, xp)
