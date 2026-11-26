class_name NeneKit
extends HeroKit
## Nene: jab -> jab -> kick (ComboChain), a spin-kick heavy that hits all around, and a
## slingshot. Guard/Aim tapped (< TAP_TIME) fires a quick shot at the lock target or straight
## ahead; held, it enters aim mode (the Hero walks at half speed and faces the camera) and Light
## fires the current ammo instead of jabbing. Skill cycles the ammo. Nene can't block.

signal ammo_changed(ammo: String)

const HIT_START := 0.35  ## fraction of a move's time before its hit lands
const HIT_LENGTH := 0.4  ## fraction of a move's time the hitbox stays open
const BUFFER_WINDOW := 0.12
const KNOCK := 2.5
const TAP_TIME := 0.2
const SNAP_DEG := 5.0
const SNAP_RANGE := 16.0
const SPIN_RADIUS := 1.6
const SHOT_HAND := Vector3(0.0, 0.9, 0.0)
const MASK_WORLD := 1
const AMMO_COLORS := {"pebble": "#9aa3ab", "seed": "#6fbf4a", "resin": "#d9a441", "spark": "#ff9a3c"}

var ammo := Cycler.new(PackedStringArray(["pebble", "seed", "resin", "spark"]))
## The most recent shot (tests and the HUD read it); may already be freed.
var last_shot: Projectile = null

var _chain := ComboChain.new()
var _clock := 0.0
var _busy_t := 0.0
var _buffer := ""
var _last_move := ""
var _aim_down := false
var _aim_t := 0.0
var _aiming := false
var _shot_cd := 0.0

var _hitbox: Hitbox = null
var _fire_in := -1.0
var _fire_info: HitInfo = null
var _fire_len := 0.0
var _spin_in := -1.0
var _spin_shape := SphereShape3D.new()

var _sling: Node3D = null
var _tween: Tween = null


func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	super.setup(p_hero, p_stats)
	_spin_shape.radius = SPIN_RADIUS
	_hitbox = Hitbox.new()
	_hitbox.name = "MeleeHitbox"
	_hitbox.set_team("hero")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.0, 1.0)
	shape.shape = box
	_hitbox.add_child(shape)
	_hitbox.position = Vector3(0.0, 0.8, -1.0)
	add_child(_hitbox)
	_build_props()


## Y-shaped slingshot from three thin boxes in the right hand, a red pouch on the hip.
func _build_props() -> void:
	if hero == null or hero.figure == null:
		return
	var fig := hero.figure
	_sling = Node3D.new()
	_sling.name = "Slingshot"
	_sling.position = Vector3(0.36, 0.45, -0.15)
	var wood := Color("#7a5230")
	_sling.add_child(LevelBuilder.box_mesh(Vector3(0.04, 0.22, 0.04), Vector3(0, 0.0, 0), wood))
	for side: float in [-1.0, 1.0]:
		var prong := LevelBuilder.box_mesh(Vector3(0.035, 0.16, 0.035), Vector3(0.04 * side, 0.16, 0), wood)
		prong.rotation = Vector3(0, 0, deg_to_rad(-25.0 * side))
		_sling.add_child(prong)
	fig.add_child(_sling)
	fig.add_child(LevelBuilder.box_mesh(Vector3(0.14, 0.14, 0.1), Vector3(-0.27, 0.22, 0.02), Color("#b03030")))


func _exit_tree() -> void:
	if _tween != null:
		_tween.kill()


# --- state ----------------------------------------------------------------------------------


func busy() -> bool:
	return _busy_t > 0.0


func is_aiming() -> bool:
	return _aiming


func current_ammo() -> String:
	return ammo.current()


## Name of the last melee move started: "jab1", "jab2", "kick" or "spin".
func last_move() -> String:
	return _last_move


func _physics_process(delta: float) -> void:
	_clock += delta
	_shot_cd = maxf(0.0, _shot_cd - delta)
	if hero == null:
		return
	if _aim_down:
		_aim_t += delta
		if not _aiming and _aim_t >= TAP_TIME:
			_aiming = true
	if _busy_t > 0.0 and _interrupted():
		_cancel_action()
		return
	if _fire_in >= 0.0:
		_fire_in -= delta
		if _fire_in < 0.0:
			_hitbox.fire(_fire_info, _fire_len)
			_fire_in = -1.0
	if _spin_in >= 0.0:
		_spin_in -= delta
		if _spin_in < 0.0:
			_spin_in = -1.0
			_spin_hit()
	if _busy_t > 0.0:
		_busy_t = maxf(0.0, _busy_t - delta)
		if _busy_t <= 0.0:
			_run_buffer()


func _interrupted() -> bool:
	match hero.state:
		Hero.State.HURT, Hero.State.DODGE, Hero.State.DEAD, Hero.State.LEDGE, Hero.State.LADDER, Hero.State.PUSH:
			return true
	return false


func _cancel_action() -> void:
	_busy_t = 0.0
	_buffer = ""
	_fire_in = -1.0
	_fire_info = null
	_spin_in = -1.0
	if _hitbox != null:
		_hitbox.cancel()
	if _tween != null:
		_tween.kill()
		_tween = null
	_rest_pose()


func _run_buffer() -> void:
	var b := _buffer
	_buffer = ""
	match b:
		"light":
			light()
		"heavy":
			heavy()


func _defer(kind: String) -> bool:
	if _busy_t <= 0.0:
		return false
	if _busy_t <= BUFFER_WINDOW:
		_buffer = kind
	return true


func _forward() -> Vector3:
	return Vector3(-sin(hero.facing), 0.0, -cos(hero.facing))


# --- melee ------------------------------------------------------------------------------------


func light() -> void:
	if hero == null:
		return
	if _aiming:
		_fire(_shot_dir(_shot_origin(), true))
		return
	if _defer("light"):
		return
	var step := _chain.press(_clock)
	if step == 3:
		_start_move(int(stat("kick_damage", 8.0)), int(stat("kick_stagger", 15.0)), stat("kick_time", 0.4), "kick")
	else:
		_start_move(int(stat("jab_damage", 6.0)), int(stat("jab_stagger", 4.0)), stat("jab_time", 0.25), "jab%d" % step)


## Spin kick: hits every enemy-side Hurtbox within SPIN_RADIUS, knocked outward.
func heavy() -> void:
	if hero == null or _aiming:
		return
	if _defer("heavy"):
		return
	if not hero.vitals.spend(stat("heavy_cost", 20.0)):
		return
	_chain.reset()
	var time := stat("spin_time", 0.55)
	_busy_t = time
	_spin_in = time * HIT_START
	_last_move = "spin"
	_play_pose("spin", time)


func _start_move(dmg: int, stagger: int, time: float, pose: String) -> void:
	_busy_t = time
	_last_move = pose
	var info := HitInfo.new()
	info.damage = dmg
	info.stagger = stagger
	info.knock = _forward() * KNOCK
	info.from_pos = hero.global_position
	info.team = "hero"
	info.source = "melee"
	_fire_info = info
	_fire_in = time * HIT_START
	_fire_len = time * HIT_LENGTH
	_play_pose(pose, time)


func _spin_hit() -> void:
	if hero == null or not hero.is_inside_tree():
		return
	var centre := hero.global_position + Vector3(0, 0.8, 0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _spin_shape
	q.transform = Transform3D(Basis.IDENTITY, centre)
	q.collision_mask = Hurtbox.LAYER_ENEMY_HIT
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var done: Dictionary = {}
	for r in hero.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var hb := r.get("collider") as Hurtbox
		if hb == null or hb.owner_node == null or done.has(hb.owner_node):
			continue
		done[hb.owner_node] = true
		if not hb.owner_node.has_method("take_hit"):
			continue
		var info := HitInfo.new()
		info.damage = int(stat("spin_damage", 10.0))
		info.stagger = int(stat("spin_stagger", 30.0))
		info.team = "hero"
		info.source = "melee"
		info.heavy = true
		info.from_pos = hero.global_position
		var away := Vector3.ZERO
		if hb.owner_node is Node3D:
			away = (hb.owner_node as Node3D).global_position - hero.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else _forward()
		info.knock = away * stat("spin_knock", 6.0)
		hb.owner_node.take_hit(info)


# --- slingshot --------------------------------------------------------------------------------


## Guard and aim are the same button for Nene.
func guard(on: bool, _fresh_press := true) -> void:
	aim(on)


## Press starts the hold timer; past TAP_TIME it is aim mode. A release before then is a tap,
## which fires a quick shot.
func aim(on: bool) -> void:
	if on:
		if _aim_down:
			return
		_aim_down = true
		_aim_t = 0.0
		return
	if not _aim_down:
		return
	var tap := not _aiming and PressClassifier.classify(_aim_t, TAP_TIME) == "light"
	_aim_down = false
	_aiming = false
	_aim_t = 0.0
	if tap:
		quick_shot()


## Drops the aim hold without firing (the Hero calls this on hurt, dodge, climb and pick-up).
func cancel_aim() -> void:
	_aim_down = false
	_aiming = false
	_aim_t = 0.0


## A shot at the lock target, or straight ahead.
func quick_shot() -> bool:
	if hero == null:
		return false
	return _fire(_shot_dir(_shot_origin(), false))


func skill() -> void:
	ammo_changed.emit(ammo.next())


func _shot_origin() -> Vector3:
	return HeroKit.clear_spawn(hero, hero.global_position + SHOT_HAND, _forward() * 0.4)


## Locked: at the target. Aiming without a lock: along the camera, snapped to a "lockable"
## within SNAP_DEG and SNAP_RANGE. Otherwise straight ahead.
func _shot_dir(from: Vector3, aimed: bool) -> Vector3:
	var t: Node3D = hero.lock_target
	if t != null and is_instance_valid(t):
		var p: Vector3 = t.call("lock_point") if t.has_method("lock_point") else t.global_position
		if (p - from).length() > 0.1:
			return (p - from).normalized()
	if aimed and hero.is_inside_tree():
		var cam := hero.get_viewport().get_camera_3d()
		if cam != null:
			var eye := cam.global_position
			var fwd := -cam.global_transform.basis.z
			var snap := _snap_target(eye, fwd)
			var at := eye + fwd * SNAP_RANGE * 2.0
			if snap != null:
				at = snap.call("lock_point") if snap.has_method("lock_point") else snap.global_position
			else:
				var q := PhysicsRayQueryParameters3D.create(eye, at, MASK_WORLD)
				var hit := hero.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					at = hit.position
			if (at - from).length() > 0.1:
				return (at - from).normalized()
	return _forward()


func _snap_target(eye: Vector3, fwd: Vector3) -> Node3D:
	var best: Node3D = null
	var best_angle := SNAP_DEG
	for n in hero.get_tree().get_nodes_in_group("lockable"):
		if not (n is Node3D) or not n.has_method("lock_point"):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var p: Vector3 = n.call("lock_point")
		if hero.global_position.distance_to(p) > SNAP_RANGE:
			continue
		var a := rad_to_deg(fwd.angle_to(p - eye))
		if a <= best_angle:
			best_angle = a
			best = n as Node3D
	return best


## Spawns a Projectile with the current ammo. False while the shot cooldown runs.
func _fire(dir: Vector3) -> bool:
	if _shot_cd > 0.0 or hero == null:
		return false
	var level := hero.get_parent()
	if level == null:
		return false
	var kind := ammo.current()
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "shot"
	info.element = kind
	info.damage = int(stat(kind + "_damage", 8.0 if kind == "pebble" else 2.0))
	info.stagger = int(stat(kind + "_stagger", 0.0))
	if kind == "resin":
		info.slow = stat("resin_slow", 0.4)
		info.slow_time = stat("resin_time", 3.0)
	var p := Projectile.new()
	p.name = "Shot"
	p.info = info
	p.dir = dir
	p.team = "hero"
	p.speed = stat("shot_speed", 30.0)
	p.max_range = stat("shot_range", 16.0)
	p.radius = 0.15
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	mi.mesh = sm
	var col := Color(str(AMMO_COLORS.get(kind, "#ffffff")))
	mi.material_override = Toon.material(col, false, col if kind == "spark" else Color.BLACK)
	p.add_visual(mi)
	var from := _shot_origin()
	level.add_child(p)
	p.global_position = from
	last_shot = p
	_shot_cd = stat("shot_cooldown", 0.35)
	_play_pose("shot", 0.15)
	return true


# --- placeholder poses ------------------------------------------------------------------------


func _rest_pose() -> void:
	if _sling != null:
		_sling.position = Vector3(0.36, 0.45, -0.15)
	if hero != null and hero.figure != null:
		hero.figure.rotation = Vector3.ZERO


func _play_pose(pose: String, time: float) -> void:
	if hero == null or hero.figure == null:
		return
	if _tween != null:
		_tween.kill()
	_rest_pose()
	_tween = create_tween()
	match pose:
		"jab1", "jab2", "shot":
			if _sling != null:
				_tween.tween_property(_sling, "position:z", -0.45, time * 0.4)
				_tween.tween_property(_sling, "position:z", -0.15, time * 0.4)
		"kick":
			_tween.tween_property(hero.figure, "rotation:x", deg_to_rad(-15.0), time * 0.4)
			_tween.tween_property(hero.figure, "rotation:x", 0.0, time * 0.4)
		"spin":
			_tween.tween_property(hero.figure, "rotation:y", TAU, time * 0.8)
	_tween.tween_callback(_rest_pose)
