class_name FlierBrain
extends RefCounted
## Pure shadow-bat decision function: idle -> circle (seen, in aggro) -> windup after
## CIRCLE_TIME in attack range -> dive (DIVE_TIME) -> recover -> circle. Stagger -> recover.

const CIRCLE_TIME := 1.5
const DIVE_TIME := 0.6
const STAGGER_TIME := 0.6
const GIVE_UP_FACTOR := 1.5


static func decide(state: String, dist: float, state_time: float, def: Dictionary,
		can_see: bool) -> String:
	var aggro := float(def.get("aggro", 12.0))
	match state:
		"idle":
			if can_see and dist <= aggro:
				return "circle"
		"circle":
			if dist > aggro * GIVE_UP_FACTOR:
				return "idle"
			if state_time >= CIRCLE_TIME and dist <= float(def.get("attack_range", 6.0)):
				return "windup"
		"windup":
			if state_time >= float(def.get("windup", 0.5)):
				return "dive"
		"dive":
			if state_time >= DIVE_TIME:
				return "recover"
		"recover":
			if state_time >= float(def.get("recover", 1.2)):
				return "circle"
		"stagger":
			if state_time >= STAGGER_TIME:
				return "recover"
		"dead":
			return "dead"
	return state
