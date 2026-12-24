class_name LadyBrain
extends RefCounted
## Pure decision rules for the White Lady (World 5 boss). She drifts round the hero and calls a wave
## over the lake or comes close and sweeps a long sleeve. Phase 2 opens with "summon": false selves
## and three bells that ward her. Phase 3 opens with "sink": the outer stones go down, and every wave
## is followed by a second one across it.

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 22.0
const DRIFT_TIME := 1.3
const NEAR := 2.9
const COME_MAX := 1.8
const SWEEP_TELL := 0.95
const SWEEP_TIME := 0.4
const WAVE_TELL := 1.6
const WAVE_TIME := 1.1
const SUMMON_TIME := 1.8
const SINK_TIME := 2.0
const STUN_TIME := 3.6
const STUN_MULT := 1.5
const WARD_MULT := 0.35
const RECOVER := [2.3, 2.0, 1.8]
## Attacks before the bells may rise again once they have all been rung.
const WARD_REST := 4
const ATTACKS := {1: ["wave", "sweep"], 2: ["sweep", "wave", "sweep"], 3: ["wave", "sweep"]}
const DOUBLES := [0, 2, 3]


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	return 3 if r <= PHASE3 else (2 if r <= PHASE2 else 1)


static func attack_at(phase: int, i: int) -> String:
	var list: Array = ATTACKS[clampi(phase, 1, 3)]
	return str(list[posmod(i, list.size())])


static func doubles_for(phase: int) -> int:
	return int(DOUBLES[clampi(phase, 1, 3) - 1])


static func recover_for(phase: int) -> float:
	return float(RECOVER[clampi(phase, 1, 3) - 1])


static func damage_mult(state: String, warded: bool) -> float:
	return STUN_MULT if state == "stagger" else (WARD_MULT if warded else 1.0)


## The next state. `handled` is the last phase whose opening has played, `ward_due` true when the
## bells may rise again, `again` true once a wave's second one has been spent; `mult` lengthens tells.
static func decide(phase: int, state: String, t: float, dist: float, handled: int, attack: String,
		ward_due: bool, again: bool, mult := 1.0) -> String:
	match state:
		"idle":
			return "drift" if dist <= AGGRO else state
		"drift":
			if phase > handled:
				return "summon" if handled <= 1 else "sink"
			if t < DRIFT_TIME:
				return state
			if ward_due:
				return "summon"
			return "wind_wave" if attack == "wave" else "come"
		"come":
			return "wind_sweep" if dist <= NEAR or t >= COME_MAX else state
		"wind_sweep":
			return "sweep" if t >= SWEEP_TELL * mult else state
		"sweep":
			return "recover" if t >= SWEEP_TIME else state
		"wind_wave":
			return "wave" if t >= WAVE_TELL * mult else state
		"wave":
			if t >= WAVE_TIME:
				return "wind_wave" if phase >= 3 and not again else "recover"
		"recover":
			return "drift" if t >= recover_for(phase) else state
		"summon":
			return "drift" if t >= SUMMON_TIME else state
		"sink":
			return "drift" if t >= SINK_TIME else state
		"stagger":
			return "drift" if t >= STUN_TIME else state
	return state
