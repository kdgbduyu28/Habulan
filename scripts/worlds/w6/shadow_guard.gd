class_name ShadowGuard
extends Enemy
## Shadow guard (brain "guard"): walks behind a tall shield and turns slowly. From the front only
## the shield is hit. Ways past it, for everyone: go round; hit the shield until it drops (heavy
## blows and bashes do it fast); or land anything thrown while its spear arm is back, which finds
## the gap and staggers it at once. While it is staggered or getting its breath the front is open.

const FRONT_DOT := 0.3
## How fast it can turn, rad/s.
const TURN := 2.0
const OPEN_TIME := 1.7

var shield_up := true


## Whether a blow from `to_attacker` (flat, unit) meets the shield of a guard facing `fwd`.
static func blocks(state: String, fwd: Vector3, to_attacker: Vector3) -> bool:
	if state == "stagger" or state == "recover" or state == "attack":
		return false
	return fwd.dot(to_attacker) > FRONT_DOT


## Whether a hit finds the gap beside the shield: anything thrown, while the spear is drawn back.
static func finds_gap(state: String, source: String) -> bool:
	return state == "windup" and ["shot", "lid", "card", "spell"].has(source)


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	var d := info.from_pos - global_position
	if info.source != "melee" and target != null and is_instance_valid(target):
		d = target.global_position - global_position  # a shot's own place is already on the shield
	d.y = 0.0
	var way := d.normalized() if d.length() > 0.05 else _forward()
	if not blocks(_state, _forward(), way):
		super.take_hit(info)
		return
	if finds_gap(_state, info.source):
		super.take_hit(info)
		if _alive and _state != "stagger":
			_enter("stagger")
		return
	Audio.sfx_at("shield", global_position, randf_range(0.92, 1.08))
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv != null:
		lv.sparks(global_position + _forward() * 0.5 + Vector3.UP * 0.8, Color("#c8a2ff"))
	poise -= maxi(4, info.stagger)
	if _state == "idle":
		_enter("chase")
	if poise <= 0:
		poise = max_poise
		_enter("stagger")


func _decide(dist: float, seen: bool) -> String:
	if _state == "stagger":
		return "chase" if _state_time >= OPEN_TIME else "stagger"
	return super._decide(dist, seen)


func _enter(next: String) -> void:
	super._enter(next)
	shield_up = next != "stagger" and next != "recover" and next != "dead"
	var lk := _elook as GuardLook
	if lk != null:
		lk.pose(next)


func _physics_process(delta: float) -> void:
	_turn_left = TURN * delta
	super._physics_process(delta)


var _turn_left := 9.0


## It turns at its own pace, which is what makes going round it work.
func _face_dir(d: Vector3) -> void:
	d.y = 0.0
	if d.length() < 0.01:
		return
	if _state == "idle":
		super._face_dir(d)
		return
	var want := atan2(-d.x, -d.z)
	var step := clampf(angle_difference(_facing, want), -_turn_left, _turn_left)
	_turn_left = maxf(0.0, _turn_left - absf(step))
	_facing += step
	rotation.y = _facing
