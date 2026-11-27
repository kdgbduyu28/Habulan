class_name AswangBrain
extends RefCounted
## Pure decision rules for the Aswang (World 1 boss). Phases by hp: P1 above 66 %, P2 down to
## 33 %, P3 below. The loop: stalk (circling the arena edge) -> screech (the tell: the dive
## target locks) -> dive (a straight line) -> recover (landed: the fair window) -> stalk.
## Entering P2 first douses the arena lanterns, then summons shadow doubles; entering P3
## summons again (no douse). A timed block on the dive staggers it, then it recovers.
## `handled_phase` is the last phase whose entry was played (Aswang keeps it).

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 16.0
## Longest dive before it gives up and lands.
const DIVE_MAX := 1.6
const DOUSE_TIME := 1.2
const SUMMON_TIME := 1.0
const STAGGER_TIME := 1.0


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	if r <= PHASE3:
		return 3
	if r <= PHASE2:
		return 2
	return 1


## The screech (tell) before each dive: P1 1.0 s, P2 0.9 s, P3 0.7 s.
static func windup_for(phase: int) -> float:
	match phase:
		2:
			return 0.9
		3:
			return 0.7
	return 1.0


## The landed window after a dive: P1 2.0 s, P2 1.6 s, P3 1.2 s.
static func recover_for(phase: int) -> float:
	match phase:
		2:
			return 1.6
		3:
			return 1.2
	return 2.0


## Time circling the edge between dives.
static func stalk_for(phase: int) -> float:
	match phase:
		2:
			return 2.6
		3:
			return 2.0
	return 3.0


## Shadow doubles summoned on entering a phase (and kept up while it lasts).
static func doubles_for(phase: int) -> int:
	match phase:
		2:
			return 2
		3:
			return 3
	return 0


## The next state. `arrived`: the dive reached its locked point. `windup_mult` lengthens the
## screech (story difficulty).
static func decide(phase: int, state: String, state_time: float, dist: float,
		handled_phase := 1, arrived := false, windup_mult := 1.0) -> String:
	match state:
		"idle":
			if dist <= AGGRO:
				return "stalk"
		"stalk":
			if phase > handled_phase:
				return _phase_entry(handled_phase)
			if state_time >= stalk_for(phase):
				return "screech"
		"screech":
			if state_time >= windup_for(phase) * windup_mult:
				return "dive"
		"dive":
			if arrived or state_time >= DIVE_MAX:
				return "recover"
		"recover":
			if phase > handled_phase:
				return _phase_entry(handled_phase)
			if state_time >= recover_for(phase):
				return "stalk"
		"douse":
			if state_time >= DOUSE_TIME:
				return "summon_doubles"
		"summon_doubles":
			if state_time >= SUMMON_TIME:
				return "stalk"
		"stagger":
			if state_time >= STAGGER_TIME:
				return "recover"
		"dead":
			return "dead"
	return state


## Entering P2 (from P1) douses first; any later entry goes straight to the doubles.
static func _phase_entry(handled_phase: int) -> String:
	return "douse" if handled_phase < 2 else "summon_doubles"
