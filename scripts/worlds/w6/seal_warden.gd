class_name SealWarden
extends Enemy
## Seal warden (brain "warden"): keeper of the six seals, an elite. By turns it brings its great
## key down (a shock ring to jump) and stamps circles under the hero's feet, three in a row, that
## fill and go off. Under half its health it does both at once.

const CIRCLES := 3
## Under half its health they come with the ring: fewer of them, or a close fighter never gets a turn.
const CIRCLES_HURT := 2
const CIRCLE_R := 1.9
const CIRCLE_TIME := 1.05
const CIRCLE_GAP := 0.55

var casts := 0
var last_ring: ShockRing = null

var _left := 0
var _next := 0.0


## What its `n`th attack does: "ring", "circles" or "both".
static func attack_at(n: int, hurt: bool) -> String:
	if hurt:
		return "both"
	return "ring" if n % 2 == 0 else "circles"


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as WardenLook
	if lk != null:
		lk.pose(next)
	if next != "attack" or not is_inside_tree() or get_parent() == null:
		return
	var a := attack_at(casts, hp * 2 <= max_hp)
	casts += 1
	if a != "circles":
		Audio.sfx_at("slam", global_position, 0.8, 3.0)
		last_ring = ShockRing.new()
		last_ring.damage_q = 3
		last_ring.reach = 6.5
		last_ring.attacker = self
		get_parent().add_child(last_ring)
		last_ring.global_position = global_position + _forward() * 1.0
	if a != "ring":
		_left = CIRCLES_HURT if a == "both" else CIRCLES
		_next = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _alive or _left <= 0:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = CIRCLE_GAP
	_left -= 1
	if target != null and is_instance_valid(target) and _flat_dist(target.global_position) < 16.0:
		var at := target.global_position
		if target is Hero:
			at.y = (target as Hero).last_ground_y
		DarkBurst.at(get_parent(), at, CIRCLE_R, CIRCLE_TIME, 2, self)
