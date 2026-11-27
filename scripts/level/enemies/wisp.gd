class_name Wisp
extends Enemy
## Lantern wisp (brain "ranged"). Floats FLOAT_Y m above the floor and drifts to keep
## `keep_dist` (±1) from the target, then casts a slow orb (a Projectile on team "enemy", so a
## guarding Totoy's lid blocks it). With `hides` it is hidden by default: drawn at HIDDEN_ALPHA,
## out of group "lockable", though hits still land. It is lit (fully drawn, lockable) within
## LIGHT_RADIUS of a "light_source" node, for SPARK_TIME after a spark hit, or while revealed.
## Its wind-up always glows bright and swells to WINDUP_SCALE, hidden or not (Review Focus 5).

const FLOAT_Y := 1.6
## While recovering it sinks to RECOVER_Y (over SINK_TIME) so melee and lids can reach it.
const RECOVER_Y := 0.9
const SINK_TIME := 0.3
const HIDDEN_ALPHA := 0.12
const LIGHT_RADIUS := 4.0
const SPARK_TIME := 5.0
const WINDUP_SCALE := 1.4
const ORB_RANGE := 14.0
const BODY_Y := 0.35
const FLOOR_PROBE := 12.0

## The most recent orb (tests read it); may already be freed.
var last_orb: Projectile = null

var _hides := false
var _spark_t := 0.0
var _lit := true
var _look := ""
var _float_y := FLOAT_Y
var _strafe := 1.0
var _ghost: StandardMaterial3D = null


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_hides = bool(_def.get("hides", false))
	_strafe = 1.0 if randf() < 0.5 else -1.0
	_ghost = StandardMaterial3D.new()
	_ghost.albedo_color = Color(Color.html(str(_def.get("color", "#9fe8ff"))), HIDDEN_ALPHA)
	_ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_update_lit()


func lock_point() -> Vector3:
	return global_position + Vector3(0, BODY_Y, 0)


func is_lit() -> bool:
	return _lit


## Hidden: drawn faint and not lockable (only when the kind `hides` and nothing lights it).
func is_hidden() -> bool:
	return not _lit


func _uses_nav() -> bool:
	return false


func _alert_state() -> String:
	return "drift"


func _needs_sight() -> bool:
	return _state == "idle" or _state == "drift"


func _build_hitbox() -> void:
	pass  # the orb does the hitting


func _build_figure() -> void:
	var color := Color.html(str(_def.get("color", "#9fe8ff")))
	_figure.setup(color, 0.5)
	var body := _figure.body()
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	core.mesh = sm
	core.material_override = Toon.material(Color("#fff3c4"), false, Color("#fff3c4"))
	core.position = Vector3(0, 0.45, -0.1)
	body.add_child(core)
	_collect_meshes()
	_look = ""


func _decide(dist: float, seen: bool) -> String:
	return RangedBrain.decide(_state, dist, _state_time, _def, seen)


func take_hit(info: HitInfo) -> void:
	if info != null and info.element == "spark":
		_spark_t = SPARK_TIME
	super.take_hit(info)
	_update_lit()


func _physics_process(delta: float) -> void:
	_spark_t = maxf(0.0, _spark_t - delta)
	super._physics_process(delta)
	if _alive:
		_update_lit()


func _enter(next: String) -> void:
	super._enter(next)
	match next:
		"windup":
			_figure.scale = Vector3.ONE * WINDUP_SCALE
		"cast":
			_figure.scale = Vector3.ONE
			_cast_orb()
		_:
			if next != "dead":
				_figure.scale = Vector3.ONE
	_look = ""
	_apply_look()


func _cast_orb() -> void:
	var holder := get_parent()
	if holder == null or target == null or not is_instance_valid(target):
		return
	var from := lock_point() + _forward() * 0.3
	var aim := target.global_position + Vector3(0, 0.8, 0)
	var info := HitInfo.new()
	info.team = "enemy"
	info.source = "spell"
	info.damage_q = int(_def.get("damage_q", 2))
	info.damage = 0
	info.from_pos = from
	var p := Projectile.new()
	p.name = "Orb"
	p.info = info
	p.dir = (aim - from).normalized() if (aim - from).length() > 0.01 else _forward()
	p.team = "enemy"
	p.speed = float(_def.get("orb_speed", 7.0))
	p.max_range = ORB_RANGE
	p.radius = 0.25
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	mi.mesh = sm
	mi.material_override = Toon.material(Color("#9fe8ff"), false, Color("#9fe8ff"))
	p.add_visual(mi)
	holder.add_child(p)
	p.global_position = from
	last_orb = p


func _move(delta: float) -> void:
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	var want := Vector3.ZERO
	var spd := float(_def.get("speed", 2.5)) * speed_mult()
	if _state == "drift" and target != null and is_instance_valid(target):
		_face_target()
		var to := target.global_position - global_position
		to.y = 0.0
		var keep := float(_def.get("keep_dist", 7.0))
		var flat := to.normalized() if to.length() > 0.01 else _forward()
		if to.length() > keep + 1.0:
			want = flat * spd
		elif to.length() < keep - 1.0:
			want = -flat * spd
		else:
			want = flat.cross(Vector3.UP) * spd * 0.5 * _strafe
	elif _state == "windup" or _state == "cast":
		_face_target()
	_float_y = move_toward(_float_y, RECOVER_Y if _state == "recover" else FLOAT_Y,
			(FLOAT_Y - RECOVER_Y) / SINK_TIME * delta)
	var up := _floor_y() + _float_y - global_position.y
	want.y = clampf(up * 2.0, -spd, spd)
	want += _knock_vel
	velocity = want
	move_and_slide()
	if is_on_wall() and _state == "drift":
		_strafe = -_strafe  # bumped a wall while strafing: go the other way


func _floor_y() -> float:
	if not is_inside_tree():
		return global_position.y - FLOAT_Y
	var from := global_position + Vector3(0, 0.5, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * FLOOR_PROBE, MASK_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return global_position.y - FLOAT_Y
	return (hit.position as Vector3).y


func _near_light() -> bool:
	if not is_inside_tree():
		return false
	for n in get_tree().get_nodes_in_group("light_source"):
		if not n is Node3D:
			continue
		# A spirit lantern post lights further (its `light_radius`); torches and braziers 4 m.
		var r := float(n.get("light_radius")) if "light_radius" in n else LIGHT_RADIUS
		if (n as Node3D).global_position.distance_to(global_position) <= r:
			return true
	return false


## Lit state, group "lockable" and the look. Losing light drops any lock on it.
func _update_lit() -> void:
	var lit := not _hides or RangedBrain.is_lit(_near_light(), _spark_t, _reveal_t)
	if not _alive:
		return
	if lit != _lit or _look == "":
		_lit = lit
		if lit and not is_in_group("lockable"):
			add_to_group("lockable")
		elif not lit and is_in_group("lockable"):
			remove_from_group("lockable")
			_drop_lock()
		_look = ""
	_apply_look()


func _drop_lock() -> void:
	var lv := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if lv == null:
		return
	var lo: Variant = lv.get("lock_on")
	if lo is LockOn and (lo as LockOn).target == self:
		(lo as LockOn).release()


## "glow" while winding up (always, hidden or not), else "ghost" when hidden, else "lit".
func _apply_look() -> void:
	var want := "lit"
	if _state == "windup" and RangedBrain.windup_visible():
		want = "glow"
	elif not _lit:
		want = "ghost"
	if want == _look:
		return
	_look = want
	_flashing = false
	var glow := Toon.material(Color.WHITE, false, Color("#bff4ff"))
	for m in _meshes:
		if not is_instance_valid(m):
			continue
		var mi := m as MeshInstance3D
		match want:
			"glow":
				mi.material_override = glow
			"ghost":
				mi.material_override = _ghost if _ghost != null else _orig_mats.get(mi)
			_:
				mi.material_override = _orig_mats.get(mi)


## The wind-up glow replaces the white flashes.
func _update_flash() -> void:
	pass


func _restore_materials() -> void:
	_look = ""
	_apply_look()
