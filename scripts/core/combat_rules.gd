class_name CombatRules
extends RefCounted
## Pure combat rules: block arc, timed block, counter damage.

const GUARD_ARC_DEG := 120.0
const TIMED_WINDOW := 0.2
const COUNTER_WINDOW := 0.8
const BLOCK_STAMINA := 10.0


## `from_dir` points from the defender to the attacker. True when the XZ angle to
## `guard_fwd` is within half the arc (60 degrees, inclusive).
static func in_guard_arc(guard_fwd: Vector3, from_dir: Vector3) -> bool:
	var a := Vector3(guard_fwd.x, 0.0, guard_fwd.z)
	var b := Vector3(from_dir.x, 0.0, from_dir.z)
	if a.length() < 0.0001 or b.length() < 0.0001:
		return false
	var cos_angle := a.normalized().dot(b.normalized())
	return cos_angle >= cos(deg_to_rad(GUARD_ARC_DEG * 0.5)) - 0.00001


## Returns "none", "block" or "timed".
static func resolve_block(guarding: bool, guard_age: float, guard_fwd: Vector3, from_dir: Vector3, unblockable: bool) -> String:
	if not guarding or unblockable:
		return "none"
	if not in_guard_arc(guard_fwd, from_dir):
		return "none"
	return "timed" if guard_age <= TIMED_WINDOW else "block"


static func enemy_damage(base: int, is_counter: bool) -> int:
	return base * 2 if is_counter else base
