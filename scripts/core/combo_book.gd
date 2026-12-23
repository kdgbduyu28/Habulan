class_name ComboBook
extends RefCounted
## A light-attack chain that doesn't repeat itself. Each chain follows one of several routes (three
## moves by name); a new chain never takes the last route, nor opens with the move just made.
## Waiting PAUSE seconds before the third hit swaps in the pause finisher. Timing only; `now` is any
## monotonic clock.

const MAX := 3

var reset_after := 0.6
var pause := INF
var pause_move := ""

var _routes: Array = []
var _route := -1
var _step := 0
var _last := -1000.0
var _last_move := ""


func _init(routes: Array, p_reset := 0.6, p_pause := INF, p_pause_move := "") -> void:
	_routes = routes
	reset_after = p_reset
	pause = p_pause
	pause_move = p_pause_move


## Registers a press at `now`: {step: 1..3, move: name, paused: bool}.
func press(now: float) -> Dictionary:
	var gap := now - _last
	if _step == 0 or gap > reset_after:
		_step = 1
	else:
		_step = _step % MAX + 1
	if _step == 1 or _route < 0:
		_new_route()
	var held := _step == MAX and pause_move != "" and gap >= pause
	var move := pause_move if held else str(_routes[_route][_step - 1])
	_last = now
	_last_move = move
	return {"step": _step, "move": move, "paused": held}


## Counts another attack (out of a dodge or a sprint) as the chain's first hit.
func opened_with(move: String, now: float) -> void:
	_last_move = move
	_new_route()
	_step = 1
	_last = now


func reset() -> void:
	_step = 0
	_last = -1000.0


func _new_route() -> void:
	var open: Array[int] = []
	for i in _routes.size():
		if i != _route and str(_routes[i][0]) != _last_move:
			open.append(i)
	if open.is_empty():
		_route = (_route + 1) % _routes.size()
	else:
		_route = open[randi() % open.size()]
