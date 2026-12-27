class_name NeneKit
extends HeroKit
## Nene: Light fires the slingshot at the lock target or straight ahead, Heavy is a spin kick that
## hits all around. Guard/Aim tapped (< TAP_TIME) fires the same quick shot; held, it enters aim
## mode (the Hero walks at half speed and faces the camera): Light fires along the camera, and so
## does letting go if nothing was fired during the hold. A dodge drops the aim without a shot.
## Skill cycles the ammo. Nene can't block.
## The slingshot and pouch are HeroProps; each move plays its Figure clip (HeroAnim shows the
## aim pose while aiming).

signal ammo_changed(ammo: String)

const HIT_START := 0.35  ## fraction of a move's time before its hit lands
const BUFFER_WINDOW := 0.12
const TAP_TIME := 0.12
const SPIN_RADIUS := 1.6
const SHOT_HAND := Vector3(0.0, 0.9, 0.0)
const AMMO_COLORS := {"pebble": "#9aa3ab", "seed": "#6fbf4a", "resin": "#d9a441", "spark": "#ff9a3c"}

var ammo := Cycler.new(PackedStringArray(["pebble", "seed", "resin", "spark"]))
## The most recent shot (tests and the HUD read it); may already be freed.
var last_shot: Projectile = null

var _busy_t := 0.0
var _buffer := ""
var _last_move := ""
var _aim_down := false
var _aim_t := 0.0
var _aiming := false
var _rearmed := false  # a hold re-asserted after a forced release: never a tap shot
var _shot_cd := 0.0
var _aim_fired := false  # a shot left during this hold: letting go fires no more
var _queued_aimed := false
var _shot_queued := false  # Light pressed just before the cooldown ended

var _spin_in := -1.0
var _flying := false
var _spin_shape := SphereShape3D.new()
var _whirl: Tween = null
var _kicks := 0
var _shots := 0



func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	super.setup(p_hero, p_stats)
	_spin_shape.radius = SPIN_RADIUS


# --- state ----------------------------------------------------------------------------------


func busy() -> bool:
	return _busy_t > 0.0


func is_aiming() -> bool:
	return _aiming


func button_labels() -> Dictionary:
	return {"guard": "Aim", "skill": "Ammo"}


func current_ammo() -> String:
	return ammo.current()


## Name of the last melee move started ("spin").
func last_move() -> String:
	return _last_move


func _physics_process(delta: float) -> void:
	_shot_cd = maxf(0.0, _shot_cd - delta)
	if hero == null:
		return
	if _shot_queued and _shot_cd <= 0.0:
		_shot_queued = false
		if not _interrupted() and _busy_t <= 0.0:
			_shoot(_queued_aimed)
	if _aim_down:
		_aim_t += delta
		if not _aiming and _aim_t >= TAP_TIME:
			_aiming = true
	if _busy_t > 0.0 and _interrupted():
		_cancel_action()
		return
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
	_spin_in = -1.0
	if trail != null:
		trail.stop()
	_stop_whirl()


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


# --- attacks ----------------------------------------------------------------------------------


## Fires the slingshot: along the camera while aiming, else a quick shot. A press in the last
## BUFFER_WINDOW s of the shot cooldown fires when it ends.
func light() -> void:
	if hero == null:
		return
	if _defer("light"):
		return
	if _aiming:
		_aim_fired = true
	if _shot_cd > 0.0:
		_shot_queued = _shot_cd <= BUFFER_WINDOW
		_queued_aimed = _aiming
		return
	_shoot(_aiming)


func _shoot(aimed: bool) -> void:
	if _fire(_shot_dir(_shot_origin(), aimed)):
		did("aimed" if aimed else "quick")


## Spin kick: hits every enemy-side Hurtbox within SPIN_RADIUS, knocked outward.
func heavy() -> void:
	if hero == null or _aiming:
		return
	if _defer("heavy"):
		return
	if not hero.vitals.spend(stat("heavy_cost", 20.0)):
		return
	face_foe(3.0)
	var open := opening()
	var time := stat("spin_time", 0.55)
	_busy_t = time
	_kicks += 1
	# Three kicks in turn: round one way, round the other, and a low flying one. Out of a sprint or
	# a dodge it is always the flying one.
	_flying = open == "sprint" or open == "dodge" or _kicks % 3 == 0
	hero.step_in(_forward(), 1.5 if _flying else 0.5, time * 0.7)
	_spin_in = time * HIT_START
	_last_move = "spin"
	_play_pose("spin", time)
	_start_whirl(time)
	kick_trail(time * 0.6, Color(1.0, 0.8, 0.35, 0.75), time * 0.15)
	hero.figure.squash(-0.1)
	Audio.sfx("kick", 1.1 if _flying else 1.0)
	did("flying" if open == "sprint" or open == "dodge" else "kick")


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
		info.damage = out_damage(roundi(stat("spin_damage", 10.0)))
		info.stagger = roundi(stat("spin_stagger", 30.0))
		info.team = "hero"
		info.source = "melee"
		info.heavy = true
		info.weight = 2
		info.from_pos = hero.global_position
		var away := Vector3.ZERO
		if hb.owner_node is Node3D:
			away = (hb.owner_node as Node3D).global_position - hero.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else _forward()
		info.knock = away * stat("spin_knock", 6.0)
		var who := hb.owner_node
		who.take_hit(info)
		Feedback.hero_hit(who, info, Feedback.hit_point(who, centre))


# --- slingshot --------------------------------------------------------------------------------


## Guard and aim are the same button for Nene.
func guard(on: bool, fresh_press := true) -> void:
	aim(on, fresh_press)


## Press starts the hold timer; past TAP_TIME it is aim mode, and letting go fires along the camera.
## A release before then is a tap, which fires a quick shot. `fresh_press` false is the Hero re-asserting a button still held
## after a forced release (dodge, hurt, climb): that hold never quick-fires on release.
func aim(on: bool, fresh_press := true) -> void:
	if on:
		if _aim_down:
			return
		_aim_down = true
		_aim_t = 0.0
		_aim_fired = false
		_rearmed = not fresh_press
		return
	if not _aim_down:
		return
	var rearmed := _rearmed
	_rearmed = false
	var tap := not rearmed and not _aiming and PressClassifier.classify(_aim_t, TAP_TIME) == "light"
	var loose := _aiming and not _aim_fired and _busy_t <= 0.0
	_aim_down = false
	_aiming = false
	_aim_t = 0.0
	if tap:
		quick_shot()
	elif loose:
		if _shot_cd > 0.0:
			_shot_queued = true
			_queued_aimed = true
		else:
			_shoot(true)


## Drops the aim hold without firing (the Hero calls this on hurt, dodge, climb and pick-up).
func cancel_aim() -> void:
	_rearmed = false
	_aim_down = false
	_aiming = false
	_aim_t = 0.0


## A shot at the lock target, or straight ahead.
func quick_shot() -> bool:
	if hero == null:
		return false
	var shot := _fire(_shot_dir(_shot_origin(), false))
	if shot:
		did("quick")
	return shot


func skill() -> void:
	ammo_changed.emit(ammo.next())
	did("ammo")


func _shot_origin() -> Vector3:
	return HeroKit.clear_spawn(hero, hero.global_position + SHOT_HAND, _forward() * 0.4)


## Locked: at the target; aiming: along the camera (HeroKit.aim_dir); otherwise straight ahead.
func _shot_dir(from: Vector3, aimed: bool) -> Vector3:
	return aim_dir(from, aimed)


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
	info.sound = "spell_spark" if kind == "spark" else ""
	info.damage = out_damage(roundi(stat(kind + "_damage", 8.0 if kind == "pebble" else 2.0)))
	info.stagger = roundi(stat(kind + "_stagger", 0.0))
	if has_move("dodge_shot") and Engine.get_physics_frames() - _dodged_at < int(DODGE_SHOT_TIME * Engine.physics_ticks_per_second):
		_dodged_at = -100000
		info.damage = roundi(info.damage * DODGE_SHOT_MULT)
		info.weight = 1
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
	if kind == "pebble" and has_move("pierce"):
		p.pierce = 1
	if kind == "spark" and has_move("spark_burst"):
		p.spent.connect(func(at: Vector3) -> void: _burst(at, p.last_hit, info.damage))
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
	p.reset_physics_interpolation()
	last_shot = p
	_shot_cd = stat("shot_cooldown", 0.35)
	_shots += 1
	did(kind)
	Audio.sfx("shot", 1.0 + 0.06 * float(_shots % 3))
	_play_pose("shot", stat("shot_cooldown", 0.35))
	if hero.figure != null:
		hero.figure.kick(Vector3.BACK, 0.09)
	return true


# --- animation --------------------------------------------------------------------------------


## Plays the figure clip for a move, stretched over `time`: the spin kick -> kick,
## a shot -> shoot.
func _play_pose(pose: String, time: float) -> void:
	if hero == null or hero.figure == null:
		return
	if pose == "spin":
		hero.figure.play_move("kick", time)
	else:
		hero.figure.play_move("shoot" if _shots % 2 == 1 else "shoot_b", time, 0.25)


## Turns the figure once around during the spin kick (visual only; the hero's facing stays).
func _start_whirl(time: float) -> void:
	_stop_whirl()
	if hero.figure == null or not hero.figure.is_inside_tree():
		return
	_whirl = hero.figure.create_tween()
	_whirl.tween_property(hero.figure, "rotation:y", TAU if _kicks % 2 == 1 else -TAU, time * 0.8) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_whirl.tween_callback(_stop_whirl)


func _stop_whirl() -> void:
	if _whirl != null:
		_whirl.kill()
		_whirl = null
	if hero != null and hero.figure != null and is_instance_valid(hero.figure):
		hero.figure.rotation.y = 0.0


## The skill "Wind runner": how long after a dodge the strong shot waits, and how strong it is.
const DODGE_SHOT_TIME := 1.5
const DODGE_SHOT_MULT := 1.6
const BURST_REACH := 2.5
var _dodged_at := -100000


func dodge() -> bool:
	if not super.dodge():
		return false
	_dodged_at = Engine.get_physics_frames()
	return true


## The skill "Firecracker": a spark shot goes off where it lands. `hit` has had the shot itself.
func _burst(at: Vector3, hit: Node, damage: int) -> void:
	for e in foes_near(at, BURST_REACH):
		if e != hit:
			side_hit(e, at, damage, 12, 3.0, "spark")
	var lv := hero.get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.sparks(at, Feedback.GOLD)
