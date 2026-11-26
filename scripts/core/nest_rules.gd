class_name NestRules
extends RefCounted
## Pure spirit-nest phases. "closed" until start(); then "spawning" (the nest pulses, then calls
## on_spawned()), "closed" while the wave lives, "open" for `open_time` after on_wave_cleared()
## (the only phase that takes damage), then the next wave. Once every wave was used the last
## one repeats forever. "dead" (on_damage at 0 hp) is final.

var wave := 0
var phase := "closed"
var waves: Array = []
var open_time := 6.0
var started := false

var _open_left := 0.0


func _init(p_waves: Array = [], p_open_time: float = 6.0) -> void:
	waves = p_waves
	open_time = p_open_time


## The hero came close: spawn wave 0. Only the first call counts.
func start() -> void:
	if started or phase == "dead":
		return
	started = true
	wave = 0
	phase = "spawning"


## The wave is out: wait for it to be cleared.
func on_spawned() -> void:
	if phase == "spawning":
		phase = "closed"


func on_wave_cleared() -> void:
	if phase == "closed" and started:
		phase = "open"
		_open_left = open_time


func tick(delta: float) -> void:
	if phase != "open":
		return
	_open_left -= delta
	if _open_left <= 0.0:
		_open_left = 0.0
		wave = mini(wave + 1, maxi(0, waves.size() - 1))
		phase = "spawning"


func on_damage(hp_left: int) -> void:
	if phase != "dead" and hp_left <= 0:
		phase = "dead"


func can_take_damage() -> bool:
	return phase == "open"


## Seconds left open (0 unless open).
func open_left() -> float:
	return _open_left if phase == "open" else 0.0


## Enemy kinds of the current wave.
func spawn_list() -> Array:
	if waves.is_empty():
		return []
	var w: Variant = waves[clampi(wave, 0, waves.size() - 1)]
	return w if w is Array else []
