class_name EnemyBrain
extends RefCounted
## Pure melee-enemy decision function. Returns the next state given the current one.
## `combo_left` > 0 sends a finished attack straight back to windup (the elite's second swing).

const ATTACK_TIME := 0.25
const STAGGER_TIME := 0.6
const GIVE_UP_FACTOR := 1.5


static func decide(state: String, dist: float, state_time: float, def: Dictionary,
		can_see: bool, combo_left: int = 0) -> String:
	var aggro := float(def.get("aggro", 10.0))
	match state:
		"idle":
			if can_see and dist <= aggro:
				return "chase"
		"chase":
			if dist <= float(def.get("attack_range", 1.8)):
				return "windup"
			if dist > aggro * GIVE_UP_FACTOR:
				return "idle"
		"windup":
			if state_time >= float(def.get("windup", 0.6)):
				return "attack"
		"attack":
			if state_time >= ATTACK_TIME:
				return "windup" if combo_left > 0 else "recover"
		"recover":
			if state_time >= float(def.get("recover", 0.9)):
				return "chase"
		"stagger":
			if state_time >= STAGGER_TIME:
				return "chase"
		"dead":
			return "dead"
	return state
