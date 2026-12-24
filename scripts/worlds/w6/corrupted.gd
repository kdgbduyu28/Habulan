class_name Corrupted
extends Enemy
## An earlier world's creature with the darkness in it (brain "corrupt"). It fights like it always
## did, only faster, and what is inside goes off a moment after it falls: a circle fills where it
## stood, and anyone still in it is hurt.

const BURST_R := 2.1
const BURST_TIME := 1.0

var last_burst: DarkBurst = null


func _die() -> void:
	super._die()
	if is_inside_tree() and get_parent() != null:
		last_burst = DarkBurst.at(get_parent(), global_position, BURST_R * maxf(1.0, size_mult * 0.8), BURST_TIME,
				int(_def.get("burst_q", 1)), self)
