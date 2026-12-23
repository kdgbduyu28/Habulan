class_name TunnelBrute
extends Enemy
## Tunnel brute (brain "brute"): walks up, rears for a long tell, then charges in a straight line
## it cannot turn out of. Hitting a wall stuns it for STUN_TIME.

const CHARGE_TIME := 1.5
const STUN_TIME := 2.4
const TURN_IN_TELL := 0.55  ## the part of the tell in which it still follows the hero

var stunned := false

var _wall := false


## The brute's next state (pure): `wall` is a charge that met a wall.
static func brute_decide(state: String, dist: float, t: float, def: Dictionary, seen: bool, wall: bool) -> String:
	match state:
		"attack":
			if wall:
				return "stagger"
			return "recover" if t >= CHARGE_TIME else "attack"
		"stagger":
			return "chase" if t >= STUN_TIME else "stagger"
	return EnemyBrain.decide(state, dist, t, def, seen, 0)


func _decide(dist: float, seen: bool) -> String:
	return brute_decide(_state, dist, _state_time, _def, seen, _wall)


## The body itself is the ram, and it stays live for the whole charge.
func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 1.0) * size_mult
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.5 * size_mult, -0.35 * size_mult)


func _enter(next: String) -> void:
	super._enter(next)
	_wall = false
	stunned = next == "stagger"
	var lk := _elook as BruteLook
	if lk != null:
		lk.rear(next == "windup" or next == "attack")
	if next == "attack":
		var info := HitInfo.new()
		info.damage_q = int(_def.get("damage_q", 4))
		info.damage = 0
		info.knock = _forward() * 7.0
		info.from_pos = global_position
		info.team = "enemy"
		info.attacker = self
		_hitbox.fire(info, CHARGE_TIME)


func _move(delta: float) -> void:
	if _state == "windup" and _state_time < windup_time() * TURN_IN_TELL:
		_face_target()
	super._move(delta)
	if _state == "attack" and _state_time > 0.1 and is_on_wall():
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if absf(c.get_normal().y) < 0.4 and c.get_normal().dot(_forward()) < -0.5 and not c.get_collider() is Hero:
				_wall = true
				_hitbox.cancel()
				Audio.sfx_at("slam", global_position, 0.9, 3.0)
				var lv := get_tree().get_first_node_in_group("level") as Level
				if lv != null:
					lv.shake(Feedback.DIVE_SHAKE)
				return
