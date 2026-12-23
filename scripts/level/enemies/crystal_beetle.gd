class_name CrystalBeetle
extends Enemy
## Crystal beetle (brain "beetle"): a melee enemy whose front plate shrugs off most of a hit.
## From behind, while it staggers, or with a heavy blow, the hit lands in full.

const FRONT_MULT := 0.25


## Whether a blow from `from` meets the front plate.
func guards(from: Vector3) -> bool:
	if _state == "stagger":
		return false
	var d := from - global_position
	d.y = 0.0
	return d.length() < 0.05 or d.normalized().dot(_forward()) > 0.15


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	if info.heavy or info.damage <= 0 or not guards(info.from_pos):
		super.take_hit(info)
		return
	var soft := info.duplicate_info()
	soft.damage = maxi(1, roundi(float(info.damage) * FRONT_MULT))
	soft.stagger = roundi(float(info.stagger) * FRONT_MULT)
	soft.knock = info.knock * 0.3
	Audio.sfx_at("block", global_position, 1.5)
	super.take_hit(soft)
