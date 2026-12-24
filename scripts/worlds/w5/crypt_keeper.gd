class_name CryptKeeper
extends Enemy
## The Chapel Crypt keeper, 5-D's mini-boss (brain "keeper"): the old caretaker, still on his round
## with spade and lamp. Up close he sweeps the spade; from afar he lifts the lamp and lights rise
## under the hero's feet. Below half he also tolls his bell, which drags. A timed block or a shot at
## the raised lamp stops him.

const LAMP_TIME := 1.3
const LAMP_REST := 1.4
const LAMP_RANGE := 11.0
const TOLL_TIME := 1.0
const STUN := 2.6

var _turn := 0
var _tell_mult := 1.0


func _ready() -> void:
	super._ready()
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP


func half_down() -> bool:
	return hp * 2 <= max_hp


func _can_stagger() -> bool:
	return _state != "lamp" and _state != "toll"


func _decide(dist: float, seen: bool) -> String:
	match _state:
		"chase":
			if _state_time < 0.7:
				return _state
			if half_down() and _turn % 3 == 2:
				return "toll"
			if dist > 3.4 and dist < LAMP_RANGE and _state_time > 1.2:
				return "lamp"
		"lamp":
			return "lamp_rest" if _state_time >= LAMP_TIME * _tell_mult else _state
		"lamp_rest":
			return "chase" if _state_time >= LAMP_REST else _state
		"toll":
			return "chase" if _state_time >= TOLL_TIME else _state
		"stagger":
			return "chase" if _state_time >= STUN else _state
	return super._decide(dist, seen)


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as KeeperLook
	if lk != null:
		lk.raise = next == "lamp" or next == "toll"
	_label.visible = next == "lamp" or next == "toll" or next == "windup"
	match next:
		"lamp":
			_turn += 1
			_face_target()
			windup_started.emit()
			voice(1.1)
			_lights()
		"toll":
			_turn += 1
			windup_started.emit()
			Audio.sfx_at("echo_bell", global_position, 0.5, 5.0)
			if get_parent() != null:
				DragZone.drop(get_parent(), global_position, 6.0, 4.0, Color("#b7a0ff"))
		"windup":
			_turn += 1


## Three lights: under the hero, and to either side of the way out.
func _lights() -> void:
	if get_parent() == null or target == null or not is_instance_valid(target):
		return
	var at := Vector3(target.global_position.x, global_position.y, target.global_position.z)
	var side := _forward().cross(Vector3.UP)
	for o: Vector3 in [Vector3.ZERO, side * 3.4, -side * 3.4]:
		GroundMark.drop(get_parent(), at + o, 1.5, LAMP_TIME * _tell_mult, int(_def.get("damage_q", 4)) - 1, self)


func take_hit(info: HitInfo) -> void:
	super.take_hit(info)
	if _alive and info != null and info.source == "shot" and _state == "lamp":
		_clear_lights()  # the lamp goes out, and its lights with it
		_enter("stagger")


func on_timed_block() -> void:
	if _alive and _state == "attack":
		_enter("stagger")


func _clear_lights() -> void:
	if is_inside_tree():
		for g in get_tree().get_nodes_in_group("ground_mark"):
			if (g as GroundMark).attacker == self:
				g.queue_free()


func _die() -> void:
	_clear_lights()
	super._die()
