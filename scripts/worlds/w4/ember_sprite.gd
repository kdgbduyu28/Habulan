class_name EmberSprite
extends Wisp
## Ember sprite (brain "ember"): a hopping flame that throws fire; where the shot lands the ground
## burns a moment. Any blow puts it out: for DOUSE_TIME it sinks, smokes and can do nothing. Then
## it catches again, and for a while it can't be put out.

const DOUSE_TIME := 3.0
const FRESH_TIME := 3.0
const BURN_LIFE := 2.4

var _fresh := 0.0


func _figure_height() -> float:
	return 0.85


func is_doused() -> bool:
	return _state == "doused"


func _physics_process(delta: float) -> void:
	_fresh = maxf(0.0, _fresh - delta)
	super._physics_process(delta)


func _decide(dist: float, seen: bool) -> String:
	if _state == "doused":
		return "drift" if _state_time >= DOUSE_TIME else "doused"
	return super._decide(dist, seen)


func _enter(next: String) -> void:
	var was := _state
	super._enter(next)
	var lk := _elook as EmberLook
	if lk != null:
		lk.set_lit(next != "doused" and next != "dead")
	if next == "doused":
		Audio.sfx_at("fire_hiss", global_position, 1.2, 2.0)
	elif was == "doused" and next != "dead":
		_fresh = FRESH_TIME
		Audio.sfx_at("fire_whoosh", global_position, 1.5, -3.0)


func take_hit(info: HitInfo) -> void:
	super.take_hit(info)
	if _alive and info != null and _state != "doused" and _fresh <= 0.0:
		_enter("doused")


func _move(delta: float) -> void:
	if _state != "doused":
		super._move(delta)
		return
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	_float_y = move_toward(_float_y, 0.35, 3.0 * delta)
	velocity = _knock_vel + Vector3.UP * clampf((_floor_y() + _float_y - global_position.y) * 4.0, -4.0, 4.0)
	move_and_slide()


func _cast_orb() -> void:
	super._cast_orb()
	if last_orb == null or not is_instance_valid(last_orb):
		return
	last_orb.info.attacker = self
	for c in last_orb.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = Toon.material(Color("#ff8a3a"), false, Color("#ff8a3a"))
	last_orb.spent.connect(_landed)


func _landed(at: Vector3) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 2.0, MASK_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
		GroundPatch.spawn(get_parent(), hit.position, "embers", BURN_LIFE)
