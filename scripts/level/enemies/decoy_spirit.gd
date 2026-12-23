class_name DecoySpirit
extends Wisp
## Decoy spirit (brain "decoy"): a floating spell-thrower that splits into itself and two false
## copies when it wakes. Any hit pops a copy; only the real one has a shadow on the floor, and
## killing it takes the copies with it.

const COPIES := 2
const REMAKE := 9.0

var real: DecoySpirit = null
var copies: Array[DecoySpirit] = []

var _shadow: MeshInstance3D = null
var _again := 0.0


func is_copy() -> bool:
	return real != null


func _ready() -> void:
	super._ready()
	if is_copy():
		hp = 1
		max_hp = 1
		poise = 1
		for mi in find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	_shadow = Aswang.blob_shadow()
	_shadow.scale = Vector3(0.55, 1.0, 0.55)
	add_child(_shadow)


func _figure_height() -> float:
	return 0.95


func has_shadow() -> bool:
	return _shadow != null


func living_copies() -> int:
	var n := 0
	for c in copies:
		if is_instance_valid(c) and c.is_alive():
			n += 1
	return n


func _enter(next: String) -> void:
	var was := _state
	super._enter(next)
	if was == "idle" and next == "drift" and not is_copy():
		split.call_deferred()


## Out come the false ones, all three thrown apart so the eye loses the real one.
func split() -> void:
	if not _alive or is_copy() or not is_inside_tree() or living_copies() > 0:
		return
	copies.clear()
	_again = 0.0
	for i in COPIES:
		var c := DecoySpirit.new()
		c.name = "Copy"
		c.real = self
		c.setup(kind)
		c.target = target
		c.position = position + Vector3(cos(PI * float(i)), 0, 0.4) * 1.2
		get_parent().add_child(c, true)
		c._knock_vel = Vector3(cos(PI * float(i)), 0, sin(1.7 * float(i) + 0.4)) * 7.0
		c.alert()
		copies.append(c)
	Audio.sfx_at("screech", global_position, 1.4)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _alive:
		return
	if is_copy():
		if not is_instance_valid(real) or not real.is_alive():
			die()
		return
	if _shadow != null:
		_shadow.global_position = Vector3(global_position.x, _floor_y() + 0.03, global_position.z)
	if _state != "idle" and living_copies() == 0:
		_again += delta
		if _again >= REMAKE:
			split()


func _die() -> void:
	if _shadow != null:
		_shadow.visible = false
	super._die()
