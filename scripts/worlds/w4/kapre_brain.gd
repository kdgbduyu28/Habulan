class_name KapreBrain
extends RefCounted
## Pure decision rules for the Kapre (World 4 boss). He walks the hero down and does the next thing
## on his phase's list. P1 stomps (every third stomp is a double). P2 opens with root knots that
## shield him and adds the smoke, with one clear channel through it, and the falling branch. P3
## adds the low sweep, there and back.

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 22.0
const STALK := [1.5, 1.2, 1.0]
const RECOVER := [2.0, 1.8, 1.6]
const TELLS := {"stomp": 1.0, "restomp": 0.6, "branch": 1.3, "smoke": 1.5, "sweep": 1.2, "resweep": 0.7}
const ACTS := {"stomp": 0.35, "branch": 0.35, "smoke": 1.0, "sweep": 0.45}
const ROAR_TIME := 1.8
const STUN_TIME := 3.6
const FLINCH_TIME := 1.8
const KNOT_MULT := 0.35
const STUN_MULT := 1.6
const PLANS := [
	["stomp", "stomp", "stomp2"],
	["smoke", "branch", "stomp", "branch", "stomp2"],
	["sweep", "stomp2", "smoke", "sweep", "branch"],
]


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	return 3 if r <= PHASE3 else (2 if r <= PHASE2 else 1)


## The `n`th thing he does in a phase.
static func plan(phase: int, n: int) -> String:
	var list: Array = PLANS[clampi(phase, 1, 3) - 1]
	return str(list[posmod(n, list.size())])


## How much of a blow counts.
static func damage_mult(state: String, knots: int) -> float:
	if state == "stagger":
		return STUN_MULT
	return KNOT_MULT if knots > 0 else 1.0


## A pebble at the lit roll while he draws on it makes him cough it all out (Nene's edge).
static func interrupts(state: String, source: String) -> bool:
	return source == "shot" and state == "wind_smoke"


## What a timed block turns back on him (Totoy's edge).
static func turned_by_block(state: String) -> bool:
	return state == "branch" or state == "sweep"


static func act_of(next: String) -> String:
	return "stomp" if next == "stomp2" else next


## The next state. `next` is the plan; `again` is true while the second half of a double stomp or a
## sweep is still to come; `mult` lengthens tells.
static func decide(phase: int, state: String, t: float, dist: float, handled: int, next: String, again: bool, mult := 1.0) -> String:
	var p := clampi(phase, 1, 3) - 1
	match state:
		"idle":
			return "stalk" if dist <= AGGRO else "idle"
		"stalk":
			if phase > handled:
				return "roar"
			return "wind_" + act_of(next) if t >= float(STALK[p]) else state
		"wind_stomp", "wind_branch", "wind_smoke", "wind_sweep":
			var act := state.substr(5)
			var key := act if again or act in ["branch", "smoke"] else ("re" + act if next in ["stomp2", "sweep"] else act)
			return act if t >= float(TELLS[key]) * mult else state
		"stomp", "sweep":
			if t < float(ACTS[state]):
				return state
			return "wind_" + state if again else "recover"
		"branch", "smoke":
			return "recover" if t >= float(ACTS[state]) else state
		"recover":
			return "stalk" if t >= float(RECOVER[p]) else state
		"roar":
			return "stalk" if t >= ROAR_TIME else state
		"stagger":
			return "stalk" if t >= STUN_TIME else state
		"flinch":
			return "stalk" if t >= FLINCH_TIME else state
	return state
