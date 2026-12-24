class_name RootGuardian
extends Enemy
## Root guardian (brain "guardian"): bark all over. Blows on the bark hardly count; the glowing
## knots do. One is on its back, always lit. The one in its chest opens while it rests after a
## blow, when it is staggered, or while Teks reveals it. Its slam sends roots up in a line, over the
## cracks that show first. With `rest: true` on the marker it is the keeper of Guardian's Rest:
## much sturdier, and it calls two bark masks once, at half health.

const BARK := 0.25
const STAGGER_TIME := 1.6
const LINE := 5
const REST_HP := 420

var keeper := false
var called := false
var cracks: Array[RootSpike] = []

var _shown := false


## Share of a blow that counts: all of it on a lit knot, BARK elsewhere. `side` is 1 when struck
## from straight ahead and -1 from straight behind.
static func damage_mult(chest_open: bool, side: float) -> float:
	if side < -0.25:
		return 1.0
	return 1.0 if chest_open and side > 0.1 else BARK


func configure(m: Dictionary) -> void:
	keeper = bool(m.get("rest", false))
	if keeper:
		max_hp = REST_HP
		hp = max_hp


func chest_open() -> bool:
	return _state == "recover" or _state == "stagger" or is_revealed()


func _decide(dist: float, seen: bool) -> String:
	if _state == "stagger":
		return "chase" if _state_time >= STAGGER_TIME else "stagger"
	if keeper and not called and _state == "chase" and hp * 2 <= max_hp:
		return "call"
	if _state == "call":
		return "chase" if _state_time >= 1.2 else "call"
	var next := super._decide(dist, seen)
	return "chase" if keeper and _shown and next == "idle" else next


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	var lk := _elook as GuardianLook
	if lk != null:
		lk.open_chest(_alive and chest_open())


func _can_stagger() -> bool:
	return chest_open()


func on_timed_block() -> void:
	if _alive and _state == "attack":
		_enter("stagger")


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as GuardianLook
	if lk != null:
		lk.pose(next)
	match next:
		"chase":
			_show_bar()
		"windup":
			_crack_line()
		"attack":
			var info := HitInfo.new()
			info.damage_q = int(_def.get("damage_q", 4))
			info.damage = 0
			info.knock = _forward() * 7.0
			info.from_pos = global_position
			info.team = "enemy"
			info.attacker = self
			_hitbox.fire(info, EnemyBrain.ATTACK_TIME)
			Audio.sfx_at("slam", global_position, 0.9)
			for i in cracks.size():
				if is_instance_valid(cracks[i]):
					cracks[i].rise(0.09 * float(i + 1))
			cracks.clear()
		"stagger", "dead":
			_drop_cracks()
		"call":
			called = true
			voice(0.8, 4.0)
			_call_masks()


func _crack_line() -> void:
	_drop_cracks()
	if get_parent() == null:
		return
	for i in LINE:
		var s := RootSpike.new()
		s.attacker = self
		get_parent().add_child(s)
		s.global_position = global_position + _forward() * (1.9 + 1.25 * float(i))
		cracks.append(s)


func _drop_cracks() -> void:
	for s in cracks:
		if is_instance_valid(s):
			s.queue_free()
	cracks.clear()


func _call_masks() -> void:
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv == null:
		return
	var side := _forward().cross(Vector3.UP)
	for k: float in [-1.0, 1.0]:
		var m := lv.spawn_enemy("bark_mask", global_position + side * 2.4 * k)
		if m != null:
			m.alert()


func _show_bar() -> void:
	if not keeper or _shown:
		return
	_shown = true
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv != null and lv.hud != null:
		lv.hud.show_boss("Keeper of the Rest", self)


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	var way := info.from_pos - global_position
	way.y = 0.0
	var side := _forward().dot(way.normalized()) if way.length() > 0.05 else 1.0
	var k := damage_mult(chest_open(), side)
	var hit := info.duplicate_info()
	hit.knock = Vector3.ZERO
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * k))
	if k < 1.0:
		hit.stagger = 0
		Audio.sfx_at("block", global_position, 0.7, -2.0)
	else:
		var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
		if lv != null:
			lv.sparks(lock_point() + way.normalized() * 0.5, WoodLook.SAP)
	super.take_hit(hit)
	if _alive and _state == "idle":
		_enter("chase")
