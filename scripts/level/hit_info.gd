class_name HitInfo
extends RefCounted
## Payload of one hit. `damage_q` applies to the hero (quarters), `damage` to enemies (HP).

var damage_q: int = 1
var damage: int = 1
var stagger: int = 0
var knock := Vector3.ZERO
var from_pos := Vector3.ZERO
var unblockable: bool = false
var team: String = "enemy"


func duplicate_info() -> HitInfo:
	var c := HitInfo.new()
	c.damage_q = damage_q
	c.damage = damage
	c.stagger = stagger
	c.knock = knock
	c.from_pos = from_pos
	c.unblockable = unblockable
	c.team = team
	return c
