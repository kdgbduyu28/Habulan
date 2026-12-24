class_name TikbalangBrain
extends RefCounted
## Pure decision rules for the Tikbalang (World 3 boss). He prowls round the hero, then either
## steps into the mist and charges down a lane among silhouettes of himself, or, when the hero is
## close, turns and kicks. Phases by hp: P1 one lane; P2 opens with a howl that wakes the wind and
## breaks the arena's edges; P3 howls it round and every charge comes back a second time.

const PHASE2 := 0.66
const PHASE3 := 0.33
const AGGRO := 20.0
const KICK_REACH := 3.4
const PROWL_MIN := 1.1
const FADE_TIME := 0.55
const TELL := 1.35
const TURN_TIME := 0.8
const KICK_TELL := 0.8
const KICK_TIME := 0.35
const HOWL_TIME := 1.8
const STUN_TIME := 3.4
const FLINCH_TIME := 1.6
const CHARGE_MAX := 2.4
const STUN_MULT := 1.6
const RECOVER := [1.9, 1.6, 1.4]
## Silhouettes beside him in each phase.
const DOUBLES := [2, 3, 4]


static func phase_for(hp: int, max_hp: int) -> int:
	if max_hp <= 0:
		return 1
	var r := float(hp) / float(max_hp)
	return 3 if r <= PHASE3 else (2 if r <= PHASE2 else 1)


static func doubles_for(phase: int) -> int:
	return int(DOUBLES[clampi(phase, 1, 3) - 1])


static func recover_for(phase: int) -> float:
	return float(RECOVER[clampi(phase, 1, 3) - 1])


## A pebble in the middle of a tell breaks it off (Nene's edge).
static func interrupts(state: String, source: String) -> bool:
	return source == "shot" and ["wind_charge", "wind_kick", "turn"].has(state)


static func damage_mult(state: String) -> float:
	return STUN_MULT if state == "stagger" else 1.0


## Lane offsets in metres, his own first: 0, then the silhouettes to either side.
static func lanes(count: int, gap: float) -> Array[float]:
	var out: Array[float] = [0.0]
	for i in count:
		out.append(gap * float(i / 2 + 1) * (1.0 if i % 2 == 0 else -1.0))
	return out


## The next state. `ended` is a charge that reached its lane's end, `stone` one that met a standing
## stone; `again` is true once the second charge of a pair has been spent; `mult` lengthens tells.
static func decide(phase: int, state: String, t: float, dist: float, handled: int, ended: bool, stone: bool,
		again: bool, mult := 1.0) -> String:
	match state:
		"idle":
			return "prowl" if dist <= AGGRO else "idle"
		"prowl":
			if phase > handled:
				return "howl"
			if t < PROWL_MIN:
				return "prowl"
			return "wind_kick" if dist <= KICK_REACH else "fade"
		"fade":
			return "wind_charge" if t >= FADE_TIME else state
		"wind_charge":
			return "charge" if t >= TELL * mult else state
		"turn":
			return "charge" if t >= TURN_TIME * mult else state
		"charge":
			if stone:
				return "stagger"
			if ended or t >= CHARGE_MAX:
				return "turn" if phase >= 3 and not again else "recover"
		"wind_kick":
			return "kick" if t >= KICK_TELL * mult else state
		"kick":
			return "recover" if t >= KICK_TIME else state
		"recover":
			return "prowl" if t >= recover_for(phase) else state
		"howl":
			return "prowl" if t >= HOWL_TIME else state
		"stagger":
			return "prowl" if t >= STUN_TIME else state
		"flinch":
			return "prowl" if t >= FLINCH_TIME else state
	return state
