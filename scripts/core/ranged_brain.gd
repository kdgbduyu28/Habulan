class_name RangedBrain
extends RefCounted
## Pure lantern-wisp decision function: idle -> drift (seen, in aggro); drift keeps its distance
## (the Wisp moves) and winds up once in attack range, visible, after DRIFT_TIME; windup -> cast
## (CAST_TIME, the orb leaves) -> recover -> drift. Stagger -> drift.

const DRIFT_TIME := 1.0
const CAST_TIME := 0.2
const STAGGER_TIME := 0.6
const GIVE_UP_FACTOR := 1.5


static func decide(state: String, dist: float, state_time: float, def: Dictionary,
		can_see: bool) -> String:
	var aggro := float(def.get("aggro", 14.0))
	match state:
		"idle":
			if can_see and dist <= aggro:
				return "drift"
		"drift":
			if dist > aggro * GIVE_UP_FACTOR:
				return "idle"
			if can_see and state_time >= DRIFT_TIME and dist <= float(def.get("attack_range", 12.0)):
				return "windup"
		"windup":
			if state_time >= float(def.get("windup", 0.8)):
				return "cast"
		"cast":
			if state_time >= CAST_TIME:
				return "recover"
		"recover":
			if state_time >= float(def.get("recover", 2.0)):
				return "drift"
		"stagger":
			if state_time >= STAGGER_TIME:
				return "drift"
		"dead":
			return "dead"
	return state


## The wind-up glow shows even while the wisp is hidden: nothing fires from the dark unseen.
static func windup_visible() -> bool:
	return true


## Lit (fully drawn, lockable) near a light source, for a while after a spark hit, or while
## revealed.
static func is_lit(near_light: bool, spark_t: float, reveal_t: float) -> bool:
	return near_light or spark_t > 0.0 or reveal_t > 0.0
