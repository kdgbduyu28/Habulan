class_name CombatMath
extends RefCounted


## Defence softens a hit: 100 defence halves it.
static func mitigate(raw: float, defence: float) -> float:
	return raw * 100.0 / (100.0 + maxf(defence, 0.0))


## One hit: power x multiplier, maybe a crit, then defence. Always at least 1.
static func roll_hit(power: float, multiplier: float, defence: float, crit_chance: float,
		crit_mult: float, rng: RandomNumberGenerator) -> Dictionary:
	var crit := rng.randf() < crit_chance
	var raw := power * multiplier * (crit_mult if crit else 1.0)
	var amount := maxi(1, roundi(mitigate(raw, defence)))
	return {"amount": amount, "crit": crit}
