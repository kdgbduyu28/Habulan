class_name AutoScale
extends RefCounted
## Decides how sharp the 3D picture is drawn, from how long frames take: a step down when frames fall
## behind, a step back up after a long smooth stretch. A step up that fails at once is not tried
## again, and if even the lowest step gains nothing (something else is slow, or the screen itself is
## capped) the picture goes back to full.

const STEPS: Array[float] = [1.0, 0.85, 0.7, 0.6]
const WINDOW := 1.5  ## s a reading takes
const HITCH := 0.25  ## a frame longer than this is loading, not drawing
const SLOW := 0.85  ## of the target: below it a step down
const SMOOTH := 0.95
const CLIMB_AFTER := 20.0
const GAIN := 1.1  ## the lowest step must be this much faster than full, or it is no use
const REST := 60.0  ## s before trying again after that

var _step := 0
var _floor := 0  ## no climbing above this step again
var _time := 0.0
var _frames := 0
var _smooth := 0.0
var _since_climb := 1000.0
var _first_fps := 0.0
var _rest := 0.0


func scale() -> float:
	return STEPS[_step]


## Nothing more to take off: at the lowest step, or that gained nothing.
func is_spent() -> bool:
	return _step == STEPS.size() - 1 or _rest > 0.0


## The frame rate asked for came down: every step may be tried again, one at a time.
func relax() -> void:
	_floor = 0
	_time = 0.0
	_frames = 0
	_smooth = 0.0
	_since_climb = 1000.0
	_rest = 0.0


func reset() -> void:
	_step = 0
	_floor = 0
	_time = 0.0
	_frames = 0
	_smooth = 0.0
	_since_climb = 1000.0
	_rest = 0.0


## One drawn frame. True when the scale changed.
func feed(delta: float, target_fps: float) -> bool:
	if delta <= 0.0 or delta > HITCH:
		return false
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return false
	var fps := float(_frames) / _time
	var took := _time
	_time = 0.0
	_frames = 0
	_since_climb += took
	if _rest > 0.0:
		_rest -= took
		return false
	var before := _step
	if fps < target_fps * SLOW:
		_smooth = 0.0
		if _step == 0:
			_first_fps = fps
		if _step < STEPS.size() - 1:
			_step += 1
			if _since_climb < CLIMB_AFTER:
				_floor = _step
		elif fps < _first_fps * GAIN:
			_step = 0
			_floor = 0
			_rest = REST
	elif fps >= target_fps * SMOOTH:
		_smooth += took
		if _smooth >= CLIMB_AFTER and _step > _floor:
			_step -= 1
			_smooth = 0.0
			_since_climb = 0.0
	return _step != before
