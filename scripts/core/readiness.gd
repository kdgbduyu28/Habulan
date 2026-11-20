class_name Readiness
extends RefCounted
## Is a hero ready for a dungeon? Only a warning; entering is never blocked.

enum { GREEN, YELLOW, RED }

const COLORS := [Color("#5fc46a"), Color("#e8c547"), Color("#e0533f")]
const LABELS := ["Ready", "Risky", "Dangerous"]


static func of(hero_level: int, recommended: int) -> int:
	var gap := recommended - hero_level
	if gap <= 0:
		return GREEN
	if gap <= 2:
		return YELLOW
	return RED
