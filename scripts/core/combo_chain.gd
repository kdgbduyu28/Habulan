class_name ComboChain
extends RefCounted
## Light-attack chain timing: steps 1..MAX; a press more than RESET seconds after the last one
## restarts at 1, and the step after MAX wraps to 1. Pure logic; `now` is any monotonic clock.

const RESET := 0.6
const MAX := 3

var _step := 0
var _last := -1000.0


## Registers a press at `now` and returns its step (1..MAX).
func press(now: float) -> int:
	if _step == 0 or now - _last > RESET:
		_step = 1
	else:
		_step = _step % MAX + 1
	_last = now
	return _step


func reset() -> void:
	_step = 0
	_last = -1000.0
