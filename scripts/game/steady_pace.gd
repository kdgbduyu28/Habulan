class_name SteadyPace
extends RefCounted
## A phone that can't come near 60 FPS however plain the picture (see AutoScale) swings between 35
## and 50, which looks worse than an even 30. This notices, and asks for 30 to be held. It stays
## held until the game is closed or a graphics setting changes: trying again would be the very
## unevenness it is there to stop.

const HOLD := 30
const WINDOW := 6.0  ## s a reading takes
const NEAR := 0.75  ## of the target: a rate above this is left alone
const LEAST := 33.0  ## at this rate or less there is nothing to even out, or the screen itself is capped

var holding := false
var _time := 0.0
var _frames := 0


func reset() -> void:
	holding = false
	_time = 0.0
	_frames = 0


## One drawn frame. `spent`: nothing more can be taken off the picture. True when it starts holding.
func feed(delta: float, target_fps: float, spent: bool) -> bool:
	if holding or not spent:
		_time = 0.0
		_frames = 0
		return false
	if delta <= 0.0 or delta > AutoScale.HITCH:
		return false
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return false
	var fps := float(_frames) / _time
	_time = 0.0
	_frames = 0
	holding = fps > LEAST and fps < target_fps * NEAR
	return holding
