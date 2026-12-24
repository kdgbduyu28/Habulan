class_name HornedCharger
extends TunnelBrute
## Horned charger (brain "charger"): a stone-backed tamaraw that rushes twice. The second rush
## comes from a shorter tell, straight at wherever the hero dodged to. A wall ends it early.

const SECOND_TELL := 0.55

var _second := false


## Which state follows (pure): a rush that met nothing turns into the second one.
static func charger_decide(state: String, dist: float, t: float, def: Dictionary, seen: bool, wall: bool, second: bool) -> String:
	if state == "attack" and not wall and t >= CHARGE_TIME * 0.7:
		return "recover" if second else "windup"
	if state == "windup" and second:
		return "attack" if t >= float(def.get("windup", 1.0)) * SECOND_TELL else "windup"
	return brute_decide(state, dist, t, def, seen, wall)


func _decide(dist: float, seen: bool) -> String:
	return charger_decide(_state, dist, _state_time, _def, seen, _wall, _second)


func _enter(next: String) -> void:
	if next == "windup":
		_second = _state == "attack"
	elif next != "attack":
		_second = false
	super._enter(next)
	if next == "windup":
		Audio.sfx_at("hoof", global_position, 0.8, 3.0)
