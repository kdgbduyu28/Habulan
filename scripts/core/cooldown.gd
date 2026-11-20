class_name Cooldown
extends RefCounted

const MAX_CDR := 0.4


## Each rank above 1 shortens the cooldown 5%; cooldown reduction is capped at 40%.
static func effective(base: float, rank: int, cdr: float) -> float:
	return base * (1.0 - 0.05 * (maxi(rank, 1) - 1)) * (1.0 - minf(maxf(cdr, 0.0), MAX_CDR))
