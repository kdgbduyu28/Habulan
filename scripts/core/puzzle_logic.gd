class_name PuzzleLogic
extends RefCounted
## Pure puzzle rules shared by the scene objects and the solver: gate modes, switch hold
## timers, plate presses and which hit sources a switch accepts.

const ALL_SOURCES: Array = ["melee", "lid", "shot", "card", "spell"]
## Pseudo-source for Teks's gust (source "spell", element "gust"): a switch counts a gust only
## when its `accepts` lists "gust" (never by default). Its "spell" entry means the spark.
const GUST := "gust"
## A high rope only Nene's shot reaches (spec), unless the marker lists `accepts`.
const ROPE_SOURCES: Array = ["shot"]


## "any": one active source opens it; anything else ("all"): every source must be active.
## A gate with no sources never opens.
static func gate_open(mode: String, states: Array[bool]) -> bool:
	if states.is_empty():
		return false
	if mode == "any":
		return states.has(true)
	return not states.has(false)


## One step of a switch timer. Returns [active, t_left]. `hold` <= 0 latches (stays on).
static func switch_tick(active: bool, t_left: float, delta: float, hold: float) -> Array:
	if not active:
		return [false, 0.0]
	if hold <= 0.0:
		return [true, 0.0]
	var left := t_left - delta
	if left <= 0.0:
		return [false, 0.0]
	return [true, left]


## Any block on it (light or heavy) presses it; so does a hero when `stand` is set.
static func plate_pressed(stand: bool, hero_on: bool, block_weights: Array) -> bool:
	return not block_weights.is_empty() or (stand and hero_on)


## Whether `source` is in the accepted list. An empty list accepts everything.
static func accepts(allowed: Array, source: String) -> bool:
	return allowed.is_empty() or allowed.has(source)


## The source a switch checks for `info`: GUST for a gust, else the hit's source.
static func switch_source(source: String, element: String) -> String:
	return GUST if element == GUST else source


## A switch marker's accepted sources: its `accepts` list, else the rope or post default.
static func switch_accepts(m: Dictionary) -> Array:
	var a: Variant = m.get("accepts")
	if a is Array and not (a as Array).is_empty():
		var out: Array = []
		for s in (a as Array):
			out.append(str(s))
		return out
	if str(m.get("style", "post")) == "rope":
		return ROPE_SOURCES.duplicate()
	return ALL_SOURCES.duplicate()
