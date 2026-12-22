class_name KingBrain
extends RefCounted
## Pure decision rules for the Duwende King (World 2 boss). He walks the hero down (`stalk`),
## winds up one of the phase's attacks, strikes, and is spent (`recover`): the fair window, with
## the crystal pack on his back open. Phases by hp: P1 hammer (sweep, slam); P2 opens with tin
## soldiers and adds rolling gears; P3 first shrinks the safe floor, then adds the crystal pulse,
## which a heavy hit or a spark on the pack stops.

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 18.0
const SWEEP_REACH := 3.6
const SWEEP_TIME := 0.35
const SLAM_TIME := 0.45
const GEARS_TIME := 0.6
const SUMMON_TIME := 1.4
const SHRINK_TIME := 2.2
const PULSE_TIME := 4.5
const BLAST_TIME := 0.5
const STAGGER_TIME := 3.0
const STALK_MIN := 0.9
## A sweep he can't reach the hero with turns into a slam after this long.
const STALK_MAX := 3.5

const ATTACKS := {
	1: ["sweep", "slam"],
	2: ["gears", "sweep", "slam", "summon"],
	3: ["pulse", "sweep", "slam", "sweep"],
}
const TELLS := {"sweep": 0.9, "slam": 1.1, "gears": 1.0}
const FRONT_MULT := 0.25
const PACK_MULT := 3.0
## How far behind his shoulders counts as the back (dot with his facing).
const BACK_DOT := 0.1


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	return 3 if r <= PHASE3 else (2 if r <= PHASE2 else 1)


## The phase's `n`th attack. Soldiers are only called when none are left.
static func attack_at(phase: int, n: int, soldiers := 0) -> String:
	var list: Array = ATTACKS.get(phase, ATTACKS[1])
	var a := str(list[posmod(n, list.size())])
	return "slam" if a == "summon" and soldiers > 0 else a


static func tell_for(attack: String, phase: int) -> float:
	return float(TELLS.get(attack, 1.0)) * (1.0 - 0.1 * float(phase - 1))


static func recover_for(phase: int) -> float:
	return [2.8, 2.5, 2.2][clampi(phase, 1, 3) - 1]


## The pack is open while he is spent, stunned, or charging the pulse.
static func pack_open(state: String) -> bool:
	return ["recover", "stagger", "pulse"].has(state)


## Damage multiplier for a blow from direction `to_attacker` (flat, unit) at a king facing `fwd`.
static func damage_mult(state: String, fwd: Vector3, to_attacker: Vector3) -> float:
	if fwd.dot(to_attacker) >= BACK_DOT:
		return FRONT_MULT
	return PACK_MULT if pack_open(state) else 1.0


static func stops_pulse(state: String, behind: bool, heavy: bool, element: String) -> bool:
	return state == "pulse" and behind and (heavy or element == "spark")


## The next state. `attack` is attack_at for the current count; `mult` lengthens the tells
## (story difficulty).
static func decide(phase: int, state: String, t: float, dist: float, handled: int, attack: String,
		mult := 1.0) -> String:
	match state:
		"idle":
			return "stalk" if dist <= AGGRO else "idle"
		"stalk":
			if phase > handled:
				return "shrink" if phase >= 3 else "summon"
			if t < STALK_MIN or dist > AGGRO:
				return "stalk"
			if attack == "sweep":
				if dist <= SWEEP_REACH:
					return "wind_sweep"
				return "wind_slam" if t >= STALK_MAX else "stalk"
			return attack if attack == "summon" or attack == "pulse" else "wind_" + attack
		"wind_sweep", "wind_slam", "wind_gears":
			var a := state.trim_prefix("wind_")
			return a if t >= tell_for(a, phase) * mult else state
		"sweep":
			return "recover" if t >= SWEEP_TIME else state
		"slam":
			return "recover" if t >= SLAM_TIME else state
		"gears":
			return "recover" if t >= GEARS_TIME else state
		"pulse":
			return "blast" if t >= PULSE_TIME * mult else state
		"blast":
			return "recover" if t >= BLAST_TIME else state
		"recover":
			return "stalk" if t >= recover_for(phase) else state
		"summon":
			return "stalk" if t >= SUMMON_TIME else state
		"shrink":
			return "stalk" if t >= SHRINK_TIME else state
		"stagger":
			return "stalk" if t >= STAGGER_TIME else state
	return state
