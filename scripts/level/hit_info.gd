class_name HitInfo
extends RefCounted
## Payload of one hit. `damage_q` applies to the hero (quarters), `damage` to enemies (HP).
## `source` is how it was delivered ("melee", "lid", "shot", "card", "spell") and `element`
## what it carries ("", "pebble", "seed", "resin", "spark", "gust"); puzzle objects read both.

var damage_q: int = 1
var damage: int = 1
var stagger: int = 0
var knock := Vector3.ZERO
var from_pos := Vector3.ZERO
var unblockable: bool = false
var team: String = "enemy"
var source: String = "melee"
var element: String = ""
var heavy: bool = false
## How hard it lands, for the pause, shake and sound: 0 light, 1 a combo's finisher, 2 heavy.
var weight: int = 0
## The weapon's own sound on top of the hit ("clack", "clang", "flick"), or "".
var sound: String = ""
## Speed multiplier while resin holds (0 = no slow), for `slow_time` seconds.
var slow: float = 0.0
var slow_time: float = 0.0
## Who delivered it (an enemy), or null. A Totoy timed block calls its on_timed_block().
var attacker: Object = null


func duplicate_info() -> HitInfo:
	var c := HitInfo.new()
	c.damage_q = damage_q
	c.damage = damage
	c.stagger = stagger
	c.knock = knock
	c.from_pos = from_pos
	c.unblockable = unblockable
	c.team = team
	c.source = source
	c.element = element
	c.heavy = heavy
	c.weight = weight
	c.sound = sound
	c.slow = slow
	c.slow_time = slow_time
	c.attacker = attacker if is_instance_valid(attacker) else null
	return c
