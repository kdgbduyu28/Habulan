class_name HariBrain
extends RefCounted
## Pure rules for Hari ng Kadiliman (World 6 boss). He walks the hero down (`stalk`), shows one
## attack, does it, and rests. One new thing a phase:
##   P1  shadow blades, a cleave, and two guards called in
##   P2  opens by corrupting the floor and drawing a veil held up by three seal points; adds
##       spikes under the feet. The veil stays until the three are broken, which floors him
##   P3  a duel: chained dashes and double cleaves, each chain ending in a long, honest rest

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 20.0
const CLEAVE_REACH := 3.4
const STALK_MIN := 0.7
## A cleave he can't get close enough for turns into blades after this long.
const STALK_MAX := 2.6
const STAGGER_TIME := 3.2
## The veil coming down: the best opening of the fight.
const FALL_TIME := 5.0
const FLINCH_TIME := 1.4
const VEIL_MULT := 0.15
const DASHES := 3

const ATTACKS := {
	1: ["blades", "cleave", "summon", "cleave", "blades"],
	2: ["rise", "blades", "cleave"],
	3: ["dash", "cleave", "blades", "cleave"],
}
const TELLS := {"blades": 0.95, "cleave": 0.8, "rise": 0.9, "dash": 0.8}
const ACTS := {"blades": 0.7, "cleave": 0.35, "rise": 1.9, "dash": 0.55, "summon": 1.4, "corrupt": 2.4}


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	return 3 if r <= PHASE3 else (2 if r <= PHASE2 else 1)


## The phase's `n`th attack. Guards are only called when none are left.
static func attack_at(phase: int, n: int, guards := 0) -> String:
	var list: Array = ATTACKS.get(phase, ATTACKS[1])
	var a := str(list[posmod(n, list.size())])
	return "blades" if a == "summon" and guards > 0 else a


## How many times `attack` comes in a row.
static func chain_for(attack: String, phase: int) -> int:
	if phase < 3:
		return 1
	return DASHES if attack == "dash" else (2 if attack == "cleave" else 1)


## The tell, quicker in phase 3 and for the later blows of a chain, never under 0.45 s.
static func tell_for(attack: String, phase: int, first := true) -> float:
	return maxf(0.45, float(TELLS.get(attack, 1.0)) * (0.85 if phase == 3 else 1.0) * (1.0 if first else 0.7))


static func recover_for(phase: int) -> float:
	return [2.0, 1.7, 2.7][clampi(phase, 1, 3) - 1]


static func damage_mult(state: String, veiled: bool) -> float:
	if state == "fallen" or state == "stagger":
		return 1.5
	return VEIL_MULT if veiled else 1.0


## What stops a tell: Nene's shot spoils the blades, Teks's spark spoils the spikes.
static func interrupts(state: String, source: String, element: String) -> bool:
	return state == "wind_blades" and source == "shot" or state == "wind_rise" and element == "spark"


## The next state. `handled` is the last phase whose opening has played, `points` how many seal
## points still hold the veil, `chain` how many blows of the chain are left after this one.
static func decide(phase: int, state: String, t: float, dist: float, handled: int, attack: String, chain: int,
		first: bool, points: int, mult := 1.0) -> String:
	if state.begins_with("wind_"):
		var a := state.trim_prefix("wind_")
		return a if t >= tell_for(a, phase, first) * mult else state
	match state:
		"idle":
			return "stalk" if dist <= AGGRO else "idle"
		"stalk":
			if phase >= 2 and handled < 2:
				return "corrupt"
			if t < STALK_MIN or dist > AGGRO:
				return "stalk"
			if attack == "summon":
				return "summon"
			if attack == "cleave" and dist > CLEAVE_REACH:
				return "wind_blades" if t >= STALK_MAX else "stalk"
			return "wind_" + attack
		"cleave", "dash":
			if t < float(ACTS[state]):
				return state
			return "wind_" + state if chain > 0 else "recover"
		"blades", "rise":
			return "recover" if t >= float(ACTS[state]) else state
		"summon", "corrupt":
			return "stalk" if t >= float(ACTS[state]) else state
		"recover":
			return "stalk" if t >= recover_for(phase) * (0.75 if points > 0 else 1.0) else state
		"flinch":
			return "stalk" if t >= FLINCH_TIME else state
		"stagger":
			return "stalk" if t >= STAGGER_TIME else state
		"fallen":
			return "stalk" if t >= FALL_TIME else state
	return state
