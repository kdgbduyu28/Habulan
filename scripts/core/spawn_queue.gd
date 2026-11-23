class_name SpawnQueue
extends RefCounted
## Pure spawn scheduling: a FIFO of {enemy, from, wait} entries released one at a time,
## `wait` seconds after the previous one, never while `alive` has reached the cap.
## Also expands stage JSON spawn / wave entries into queue items.

var _items: Array = []
var _timer := 0.0


## Flattens [{enemy, count, from, interval}] into one item per enemy. from "both"
## alternates left/right. Missing count = 1, missing interval = default_interval.
static func expand(entries: Array, default_interval := 0.4) -> Array:
	var out: Array = []
	for e in entries:
		if not (e is Dictionary):
			continue
		var n := maxi(int(e.get("count", 1)), 0)
		var iv := maxf(float(e.get("interval", default_interval)), 0.0)
		var from := str(e.get("from", "right"))
		for i in n:
			var side := from
			if from == "both":
				side = "left" if i % 2 == 0 else "right"
			out.append({"enemy": str(e.get("enemy", "")), "from": side, "wait": iv})
	return out


func push_all(items: Array) -> void:
	_items.append_array(items)


func size() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


func clear() -> void:
	_items.clear()
	_timer = 0.0


## Advances time and returns the items to spawn now (at most cap - alive of them).
func step(delta: float, alive: int, cap: int) -> Array:
	var out: Array = []
	if _items.is_empty():
		_timer = 0.0
		return out
	_timer -= delta
	while not _items.is_empty() and _timer <= 0.0 and alive + out.size() < cap:
		var it: Dictionary = _items.pop_front()
		out.append(it)
		_timer += float(it.get("wait", 0.0))
	_timer = maxf(_timer, 0.0)
	return out
