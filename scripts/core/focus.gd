class_name Focus
extends RefCounted
## Boy Teks's focus meter, paid for spells. Regenerates REGEN per second with no delay and
## refills at checkpoints and on respawn. Pure logic; never goes below 0 or above max_value.

## Default maximum; the Loadout sets `max_value` (level bonus, Teks focus upgrade).
const MAX := 100.0
const REGEN := 2.0

var max_value := MAX
var value := MAX


func can_spend(c: float) -> bool:
	return c >= 0.0 and value >= c


## All or nothing: returns false, with no change, when `c` is more than what is left.
func spend(c: float) -> bool:
	if not can_spend(c):
		return false
	value = maxf(0.0, value - c)
	return true


func tick(delta: float) -> void:
	if delta > 0.0:
		value = minf(max_value, value + REGEN * delta)


func refill() -> void:
	value = max_value
