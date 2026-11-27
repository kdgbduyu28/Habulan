class_name Bat
extends Enemy
## Shadow bat (brain "flier"). No gravity: it hovers `hover` m above the floor under it and
## circles the target at ORBIT_RADIUS. Wind-up: a screech "!" and two white flashes with facing
## locked. Dive: a straight line at DIVE_SPEED toward where the target was when the dive began,
## hitbox on. Gust and any staggering hit knock it out of a dive. Lockable; lock_point is its body.

const ORBIT_RADIUS := 4.0
const DIVE_SPEED := 12.0
const BODY_Y := 0.3
const FLOOR_PROBE := 12.0

var _orbit := 0.0
var _dive_dir := Vector3.FORWARD
var _hover := 2.5


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_hover = float(_def.get("hover", 2.5))
	_orbit = randf() * TAU


func lock_point() -> Vector3:
	return global_position + Vector3(0, BODY_Y, 0)


func _uses_nav() -> bool:
	return false


func _alert_state() -> String:
	return "circle"


## A small box round the body; it is the bat itself that hits.
func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 0.7, 0.9)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, BODY_Y, 0)


func _build_figure() -> void:
	var color := Color.html(str(_def.get("color", "#2b2440")))
	_figure.setup(color, 0.45)
	var body := _figure.body()
	for side: float in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 0.04, 0.3)
		wing.mesh = bm
		wing.material_override = Toon.material(color.darkened(0.2))
		wing.position = Vector3(0.42 * side, 0.5, 0.05)
		wing.rotation = Vector3(0, 0, deg_to_rad(15.0 * side))
		body.add_child(wing)
	_collect_meshes()


func _decide(dist: float, seen: bool) -> String:
	return FlierBrain.decide(_state, dist, _state_time, _def, seen)


func _enter(next: String) -> void:
	super._enter(next)
	match next:
		"dive":
			var to := global_position + _forward()
			if target != null and is_instance_valid(target):
				to = target.global_position + Vector3(0, 0.6, 0)
			var d := to - lock_point()
			_dive_dir = d.normalized() if d.length() > 0.01 else _forward()
			_face_dir(d)
			var info := HitInfo.new()
			info.damage_q = int(_def.get("damage_q", 1))
			info.damage = 0
			info.knock = _dive_dir * 3.0
			info.from_pos = global_position
			info.team = "enemy"
			_hitbox.fire(info, FlierBrain.DIVE_TIME)
		"recover", "circle", "idle":
			_hitbox.cancel()


## Gust always staggers a bat (and so ends a dive).
func _gust_hit(_info: HitInfo) -> void:
	if _state != "stagger":
		_enter("stagger")


func _move(delta: float) -> void:
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	var want := Vector3.ZERO
	var spd := float(_def.get("speed", 6.0)) * speed_mult()
	match _state:
		"circle", "recover":
			if target != null and is_instance_valid(target):
				_orbit += delta * spd / ORBIT_RADIUS * (0.5 if _state == "recover" else 1.0)
				var c := target.global_position
				var spot := Vector3(c.x + cos(_orbit) * ORBIT_RADIUS, 0.0, c.z + sin(_orbit) * ORBIT_RADIUS)
				spot.y = _floor_y() + _hover
				var to := spot - global_position
				want = to.normalized() * minf(spd, to.length() / maxf(delta, 0.001)) if to.length() > 0.01 else Vector3.ZERO
				_face_target()
		"idle", "stagger":
			var up := _floor_y() + _hover - global_position.y
			want = Vector3(0, clampf(up * 2.0, -spd, spd), 0)
		"dive":
			want = _dive_dir * DIVE_SPEED
		_:
			want = Vector3.ZERO  # windup: hangs still, facing locked
	if _state != "dive":
		want += _knock_vel
	velocity = want
	move_and_slide()


## Height of the floor under the bat (or its own height minus hover when there is none).
func _floor_y() -> float:
	if not is_inside_tree():
		return global_position.y - _hover
	var from := global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * FLOOR_PROBE, MASK_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return global_position.y - _hover
	return (hit.position as Vector3).y
