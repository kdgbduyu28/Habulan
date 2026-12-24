class_name BarkMask
extends Enemy
## Bark mask (brain "mask"): a carved face on root legs. It flings itself at the hero in one long
## hop. At half health it cracks down the middle and there are two of them, each half as sturdy.

const FLING_TIME := 0.42
const HOP := 5.0
const HALF := 0.72

var split := false  ## already cracked, or a half itself


func _decide(dist: float, seen: bool) -> String:
	if _state == "attack":
		return "recover" if _state_time >= FLING_TIME else "attack"
	return super._decide(dist, seen)


func _enter(next: String) -> void:
	super._enter(next)
	if next == "attack":
		velocity.y = HOP
		var info := HitInfo.new()
		info.damage_q = int(_def.get("damage_q", 2))
		info.damage = 0
		info.knock = _forward() * 5.0
		info.from_pos = global_position
		info.team = "enemy"
		info.attacker = self
		_hitbox.fire(info, FLING_TIME)
	var lk := _elook as MaskLook
	if lk != null:
		lk.pose(next)


func _move(delta: float) -> void:
	if _state != "attack":
		super._move(delta)
		return
	var fwd := _forward() * float(_def.get("lunge_speed", 9.0)) * speed_mult()
	velocity = Vector3(fwd.x, velocity.y - GRAVITY * delta, fwd.z)
	move_and_slide()


## A timed block sends it tumbling.
func on_timed_block() -> void:
	if _alive and _state == "attack":
		_enter("stagger")


func take_hit(info: HitInfo) -> void:
	super.take_hit(info)
	if _alive and not split and hp * 2 <= max_hp:
		_crack()


func _crack() -> void:
	split = true
	_shrink()
	Audio.sfx_at("twig", global_position, 0.7, 5.0)
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv == null:
		return
	lv.dust(global_position + Vector3.UP * 0.5, 8, 1.0)
	var side := _forward().cross(Vector3.UP)
	var at := global_position + side * 0.9
	if test_move(global_transform, side * 0.9):
		at = global_position - side * 0.9 if not test_move(global_transform, -side * 0.9) else global_position
	var twin := lv.spawn_enemy(kind, at) as BarkMask
	if twin == null:
		return
	twin.split = true
	twin.max_hp = maxi(1, max_hp / 2)
	twin.hp = mini(maxi(1, hp), twin.max_hp)
	twin._shrink()
	twin.alert()


func _shrink() -> void:
	if _figure != null:
		_figure.scale = Vector3.ONE * HALF
	var lk := _elook as MaskLook
	if lk != null:
		lk.halve()
