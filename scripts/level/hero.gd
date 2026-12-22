class_name Hero
extends CharacterBody3D
## Third-person hero controller: movement state machine. Combat lives in the kit (Task 11),
## hearts and stamina in Vitals. Origin is at the feet; the nose points toward -Z at facing 0.

signal died
signal hurt(quarters: int)
signal lid_returned
## A dodge started (LockOn lets go of its target).
signal dodged

enum State { IDLE, MOVE, AIR, LEDGE, LADDER, PUSH, DODGE, ACT, HURT, DEAD, RIDE }

const GRAVITY := 24.0
const JUMP_VELOCITY := 8.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.1
const TURN_RATE := 12.0
const GROUND_ACCEL := 40.0
const AIR_ACCEL := 14.0
const STAND_HEIGHT := 1.1
const CRAWL_HEIGHT := 0.6
const RADIUS := 0.35
const LADDER_SPEED := 2.0
const LEDGE_TIME := 0.45
const DODGE_TIME := 0.35
const DODGE_SPEED := 10.0
const DODGE_IFRAMES := 0.25
const DODGE_COST := 25.0
const HURT_TIME := 0.35
const INVULN_TIME := 0.8
const SAFE_INTERVAL := 0.5
const PUSH_REACH := 1.2  # = INTERACT_REACH: whenever the prompt shows, the push works
const INTERACT_REACH := 1.2
const ACT_SPEED_MULT := 0.4
const AIM_SPEED_MULT := 0.5
const MASK_WORLD := 1
const LAYER_HERO := 2
const MASK_WORLD_ENEMY := 1 | 4
const MASK_INTERACT := 32

var hero_id: String = ""
var vitals: Vitals = Vitals.new()
## What this hero brought into the level (set by setup()).
var loadout: Loadout = null
## Outgoing damage multiplier from the player level (HeroKit.out_damage applies it).
var damage_mult := 1.0
## HeroKit (Task 11). Untyped so this file parses before it exists; always guard with `if kit:`.
var kit: Node = null
var input: HeroInput = null
var cam_yaw := 0.0
var interact_target: Node3D = null
## A carried object (a Torch) while the hero holds one; kit presses are not forwarded then.
var carrying: Node3D = null
var lock_target: Node3D = null
var state: State = State.IDLE
var last_safe := Vector3.ZERO
## Feet y when last on the floor; an air ledge grab can never reach beyond this ground.
var last_ground_y := 0.0
var facing := 0.0
## What a conveyor under the feet adds this frame (m/s); it sets it again every frame.
var drift := Vector3.ZERO
var invulnerable := false
## Ward salt (a quick item): hits it still absorbs, while ward_time lasts.
var ward_hits := 0
var ward_time := 0.0

var layout: LevelLayout = null
var figure: Figure = null
## The signature props on the figure (HeroProps.attach): e.g. {"stick", "lid"} for Totoy.
var props: Dictionary = {}
var traversal := HeroTraversal.new()

var _walk := 2.5
var _run := 5.5
var _shape := CapsuleShape3D.new()
var _col := CollisionShape3D.new()
var _sensor := Area3D.new()
var _areas: Array[Area3D] = []
var _crawling := false
var _coyote := 0.0
var _jump_buf := 0.0
var _safe_t := 0.0
var _state_t := 0.0
var _invuln_t := 0.0
var _ledge_cd := 0.0
var _ladder_cd := 0.0
var _ladder: Area3D = null
var _push_dir := Vector3i.ZERO
var _dodge_dir := Vector3.ZERO
var _knock := Vector3.ZERO
var _tween: Tween = null
var _iframes := 0.0
var _guard_on := false
var _aim_on := false
var _zero_input := HeroInput.new()
var _front_dist := 99.0
var _front_normal := Vector3.ZERO
var _step_t := 0.0


func _init() -> void:
	traversal.hero = self
	collision_layer = LAYER_HERO
	collision_mask = MASK_WORLD_ENEMY
	floor_snap_length = 0.3
	_col.shape = _shape
	add_child(_col)
	traversal.set_crawl(false, true)
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_INTERACT
	_sensor.add_child(_stand_shape())
	add_child(_sensor)
	var hb := Hurtbox.new()
	hb.name = "Hurtbox"
	hb.set_team("hero")
	hb.owner_node = self
	hb.add_child(_stand_shape())
	add_child(hb)


## A standing-capsule collision shape centred on the body, for the interact sensor and hurtbox.
static func _stand_shape() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = STAND_HEIGHT
	cs.shape = cap
	cs.position.y = STAND_HEIGHT * 0.5
	return cs


## `loadout` (Game.profile_loadout) carries the level, upgrades and charms; null falls back to
## Loadout.default(id), a fresh save's numbers.
func setup(id: String, lay: LevelLayout, p_loadout: Loadout = null) -> void:
	hero_id = id
	layout = lay
	loadout = p_loadout if p_loadout != null else Loadout.default(id)
	var def: Dictionary = Db.hero_def(id)
	_walk = float(def.get("speed_walk", 2.5))
	_run = float(def.get("speed_run", 5.5))
	vitals.taken_mult = loadout.taken_mult
	vitals.max_quarters = maxi(1, loadout.max_quarters)
	vitals.quarters = vitals.max_quarters
	vitals.stamina_max = loadout.stamina_max
	vitals.stamina = vitals.stamina_max
	damage_mult = loadout.damage_mult
	vitals.focus = null
	if str(def.get("kit", "")) == "teks":
		vitals.focus = Focus.new()
		vitals.focus.max_value = loadout.focus_max if loadout.focus_max > 0.0 else Focus.MAX
		vitals.focus.value = vitals.focus.max_value
	_build_figure(id, def)
	kit = _make_kit()
	last_safe = global_position if is_inside_tree() else position
	last_ground_y = last_safe.y


## Swaps to hero `id` mid-level (same layout): a new figure, props and kit.
func set_hero(id: String, p_loadout: Loadout = null) -> void:
	setup(id, layout, p_loadout)


## Replaces the figure with hero `id`'s KayKit look (data/looks.json, the hero id) and its
## signature props. The old figure leaves the tree at once, taking its model, AnimationPlayer
## and props with it. No look falls back to the placeholder in the hero's colour.
func _build_figure(id: String, def: Dictionary) -> void:
	if figure != null and is_instance_valid(figure):
		if figure.get_parent() == self:
			remove_child(figure)
		figure.queue_free()
	figure = Figure.new()
	figure.name = "Figure"
	add_child(figure)
	figure.setup_model(id, STAND_HEIGHT, Color(str(def.get("color", "#c8372d"))))
	props = HeroProps.attach(figure, id)
	if _crawling:
		figure.set_crouch(true)


## Builds the HeroKit named by heroes.json `kit`. An unknown kit falls back to Totoy's kit
## and stats with a warning.
func _make_kit() -> Node:
	if kit != null and is_instance_valid(kit):
		kit.queue_free()
	var def: Dictionary = Db.hero_def(hero_id)
	var kind := str(def.get("kit", "totoy"))
	var stats: Variant = loadout.kit_stats if loadout != null else def.get("kit_stats", {})
	var k: HeroKit = null
	match kind:
		"totoy":
			k = TotoyKit.new()
		"nene":
			k = NeneKit.new()
		"teks":
			k = TeksKit.new()
		_:
			push_warning("Hero '%s': unknown kit '%s', using Totoy's as a fallback." % [hero_id, kind])
			k = TotoyKit.new()
			stats = Loadout.default("totoy").kit_stats
	k.name = "Kit"
	add_child(k)
	k.setup(self, stats if stats is Dictionary else {})
	return k


## True while the kit is in aim mode (Nene's slingshot). Kits without aim count as false.
func is_aiming() -> bool:
	return kit != null and is_instance_valid(kit) and kit.has_method("is_aiming") and bool(kit.is_aiming())


func can_push_heavy() -> bool:
	return kit != null and kit.can_push_heavy()


## The hero of the running Level (group "level"), or null.
static func current(tree: SceneTree) -> Hero:
	if tree == null:
		return null
	var lv := tree.get_first_node_in_group("level")
	if lv == null:
		return null
	var h: Variant = lv.get("hero")
	if not is_instance_valid(h):
		return null
	return h as Hero


## Reads this hero's data/heroes.json `puzzle` block. Lists ("breaks") and maps ("sources")
## answer whether they contain `value`; a bool ("reveal", "heavy_block") answers itself; a
## string ("ignite") must equal `value`.
func puzzle_can(key: String, value: String) -> bool:
	var p: Variant = Db.hero_def(hero_id).get("puzzle", {})
	if not p is Dictionary:
		return false
	var v: Variant = (p as Dictionary).get(key)
	if v is Array:
		return (v as Array).has(value)
	if v is Dictionary:
		return (v as Dictionary).has(value)
	if v is bool:
		return v
	if v is String:
		return v != "" and v == value
	return false


## Puts down whatever is carried (dodge, damage, ledge or ladder start, interact again).
func drop_carried() -> void:
	if carrying == null:
		return
	var c := carrying
	carrying = null
	if is_instance_valid(c) and c.has_method("drop"):
		c.call("drop")


## Applies damage. `info` is the Task 8 HitInfo (or null). When a kit exists its on_hit(info)
## decides: "none" lets the damage through; "block" and "timed" absorb it.
func take_damage(quarters: int, from_pos := Vector3.ZERO, info: Variant = null) -> void:
	if state == State.DEAD or _iframes > 0.0 or invulnerable or _invuln_t > 0.0:
		return
	if ward_hits > 0 and ward_time > 0.0 and not (info is HitInfo and (info as HitInfo).unblockable):
		ward_hits -= 1  # the ward salt takes the hit
		Audio.sfx("block", 0.7)
		if ward_hits <= 0:
			ward_time = 0.0
		return
	if kit:
		var res: String = kit.on_hit(info)
		if res == "timed" and info is HitInfo:
			var who: Object = (info as HitInfo).attacker
			if who != null and is_instance_valid(who) and who.has_method("on_timed_block"):
				who.call("on_timed_block")
		if (res == "timed" or res == "block") and figure != null:
			figure.play("block_hit")
		if res == "timed":
			Audio.sfx("timed_block", 1.4)
			Audio.sfx("timed_ring", 1.6)
			var lv := _level()
			if lv != null:
				lv.hit_stop(Feedback.TIMED_STOP)
				lv.sparks(global_position + Vector3.UP * 0.9 + _facing_dir() * 0.5, Feedback.GOLD)
			return
		if res == "block":
			Audio.sfx("block", 0.7)
			return
	drop_carried()
	var taken := vitals.damage(quarters)
	hurt.emit(taken)
	if taken > 0 and not vitals.is_dead():
		Audio.sfx("hurt", 0.6)  # a death plays Level's death sound instead
	if taken > 0:
		var lv := _level()
		if lv != null:
			var dive := info is HitInfo and ((info as HitInfo).attacker is Aswang or (info as HitInfo).attacker is DuwendeKing)
			lv.shake(Feedback.DIVE_SHAKE if dive else Feedback.HURT_SHAKE)
			lv.hurt_flash()
	if taken > 0 and bool(SaveGame.setting("vibration", true)) \
			and (OS.has_feature("mobile") or OS.has_feature("web")):
		Input.vibrate_handheld(40)
	if vitals.is_dead():
		_enter(State.DEAD)
		died.emit()
		return
	_invuln_t = INVULN_TIME
	var away := global_position - from_pos
	away.y = 0.0
	_knock = (away.normalized() if away.length() > 0.01 else -_facing_dir()) * 5.0
	_enter(State.HURT)


## The running Level (for combat feedback), or null.
func _level() -> Level:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("level") as Level


## Hurtbox entry point: unpacks a HitInfo into take_damage.
func take_hit(info: HitInfo) -> void:
	take_damage(info.damage_q, info.from_pos, info)


## Puts the hero back on its feet at `pos` with full vitals (respawn).
func revive(pos: Vector3) -> void:
	_kill_tween()
	_iframes = 0.0
	vitals.refill()
	global_position = pos
	last_ground_y = pos.y
	velocity = Vector3.ZERO
	_invuln_t = INVULN_TIME
	_enter(State.IDLE)


## Ward salt: absorbs the next `hits` hits within `seconds`.
func arm_ward(hits: int, seconds: float) -> void:
	ward_hits = maxi(0, hits)
	ward_time = maxf(0.0, seconds)


func _physics_process(delta: float) -> void:
	vitals.tick(delta)
	if ward_time > 0.0:
		ward_time = maxf(0.0, ward_time - delta)
		if ward_time <= 0.0:
			ward_hits = 0
	if vitals.focus != null:
		vitals.focus.tick(delta)
	_invuln_t = maxf(0.0, _invuln_t - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_ledge_cd = maxf(0.0, _ledge_cd - delta)
	_ladder_cd = maxf(0.0, _ladder_cd - delta)
	_state_t = maxf(0.0, _state_t - delta)
	var inp: HeroInput = input if input != null else _zero_input
	_areas.clear()
	for a in _sensor.get_overlapping_areas():
		_areas.append(a)
	match state:
		State.DEAD:
			_fall_only(delta, 0.0)
		State.LEDGE:
			pass
		State.LADDER:
			traversal.tick_ladder(delta, inp)
		State.HURT:
			velocity.x = _knock.x * (_state_t / HURT_TIME)
			velocity.z = _knock.z * (_state_t / HURT_TIME)
			_fall_only(delta, -1.0)
			if _state_t <= 0.0:
				_enter(State.IDLE)
		State.DODGE:
			velocity.x = _dodge_dir.x * DODGE_SPEED * loadout.dodge_mult
			velocity.z = _dodge_dir.z * DODGE_SPEED * loadout.dodge_mult
			_fall_only(delta, -1.0)
			if _state_t <= 0.0:
				_enter(State.IDLE)
		State.PUSH:
			traversal.tick_push(delta)
		State.RIDE:
			_animate()  # start_ride's tween moves the body
			return
		_:
			_free_move(delta, inp)
	drift = Vector3.ZERO
	if is_on_floor():
		last_ground_y = global_position.y
	traversal.update_safe(delta)
	_animate()


## The figure's looping state from HeroAnim, unless a one-shot owns it (hurt, dodge, death and
## the kits' actions; Figure.locomote waits for those to finish).
func _animate() -> void:
	if figure == null or not is_instance_valid(figure):
		return
	match state:
		State.DEAD, State.HURT, State.DODGE:
			return
	figure.locomote(HeroAnim.state_for(self))


func is_crawling() -> bool:
	return _crawling


func _kill_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null


func _release_kit_holds() -> void:
	if not kit:
		return
	# A forced release (hurt, dodge, climb, pick-up) must not count as a tap.
	if kit.has_method("cancel_aim"):
		kit.cancel_aim()
	if _guard_on:
		_guard_on = false
		kit.guard(false)
	if _aim_on:
		_aim_on = false
		kit.aim(false)


func _enter(s: State) -> void:
	_kill_tween()
	if s != State.IDLE and s != State.MOVE and s != State.AIR and s != State.ACT:
		_release_kit_holds()
	var was := state
	state = s
	match s:
		State.HURT:
			_state_t = HURT_TIME
		State.DODGE:
			_state_t = DODGE_TIME
			_iframes = DODGE_IFRAMES
		State.DEAD:
			velocity = Vector3.ZERO
	_animate_enter(s, was)


## One-shot clips for the states Hero enters itself, fitted to their timers.
func _animate_enter(s: State, was: State) -> void:
	if figure == null or not is_instance_valid(figure):
		return
	match s:
		State.HURT:
			figure.play_over("hurt", HURT_TIME)
		State.DODGE:
			figure.play_over("dodge", DODGE_TIME)
		State.DEAD:
			figure.play("death")
		State.IDLE:
			if was == State.DEAD:
				figure.play("idle")  # revived: the death pose lets go


## Gravity and slide only (HURT, DODGE, DEAD). `zero_h` >= 0 zeroes horizontal velocity.
func _fall_only(delta: float, zero_h: float) -> void:
	if zero_h >= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _free_move(delta: float, inp: HeroInput) -> void:
	traversal.update_crawl()
	_forward_kit(inp)
	var busy: bool = kit != null and kit.busy()
	if busy and state != State.ACT:
		state = State.ACT
	elif not busy and state == State.ACT:
		state = State.IDLE

	if is_on_floor():
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)
	_jump_buf = JUMP_BUFFER if inp.pressed.get("jump", false) else maxf(0.0, _jump_buf - delta)

	var wish := HeroMotion.camera_relative(inp.move, cam_yaw)
	var speed := HeroMotion.speed_for(inp.move.length(), _walk, _run)
	if _crawling:
		speed = minf(speed, _walk)
	if state == State.ACT:
		speed *= ACT_SPEED_MULT
	if is_aiming():
		speed *= AIM_SPEED_MULT
	var target := wish.normalized() * speed if speed > 0.0 else Vector3.ZERO
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	var h := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, accel * delta)
	velocity.x = h.x
	velocity.z = h.z

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if _jump_buf > 0.0 and _coyote > 0.0 and not _crawling and state != State.ACT:
		velocity.y = JUMP_VELOCITY
		_coyote = 0.0
		_jump_buf = 0.0
		floor_snap_length = 0.0
	elif is_on_floor():
		floor_snap_length = 0.3

	_update_facing(delta, wish)
	if drift != Vector3.ZERO and is_on_floor():
		velocity += drift
		move_and_slide()
		velocity -= drift
	else:
		move_and_slide()

	if state != State.ACT:
		if not is_on_floor():
			state = State.AIR
		elif Vector3(velocity.x, 0.0, velocity.z).length() > 0.1:
			state = State.MOVE
		else:
			state = State.IDLE
	_tick_steps(delta)

	traversal.update_front()
	if inp.pressed.get("interact", false) and interact_target != null \
			and is_instance_valid(interact_target) and interact_target.has_method("interact"):
		interact_target.call("interact", self)
	if state == State.ACT:
		return
	if inp.pressed.get("dodge", false) and is_on_floor() and traversal.try_dodge(wish):
		return
	if traversal.try_ladder(wish):
		return
	var holding: bool = inp.held.get("interact", false)
	if traversal.tick_block_use(delta, inp, wish):
		return
	if holding and traversal.try_push(wish):
		return
	if not holding and _ledge_cd <= 0.0 and inp.move.length() > 0.3 and traversal.wants_ledge():
		traversal.try_ledge()


## Footsteps while walking or running on the floor (Footsteps sets the cadence).
func _tick_steps(delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z).length()
	if not is_on_floor() or flat <= 0.5:
		_step_t = Footsteps.RUN_GAP  # the first step of a new walk sounds soon
		return
	_step_t += delta
	if Footsteps.due(_step_t, flat > (_walk + _run) * 0.5):
		_step_t = 0.0
		Audio.sfx("step", 0.9 if _crawling else 1.0)


## Forwards presses and held changes to the kit (all guarded; no kit means no-op).
func _forward_kit(inp: HeroInput) -> void:
	if not kit or carrying != null:
		return
	if inp.pressed.get("attack_light", false):
		kit.light()
	if inp.pressed.get("attack_heavy", false):
		kit.heavy()
	if inp.pressed.get("skill", false):
		kit.skill()
	var g: bool = inp.held.get("guard", false)
	if g != _guard_on:
		_guard_on = g
		kit.guard(g, inp.pressed.get("guard", false))
	var a: bool = inp.held.get("aim", false)
	if a != _aim_on:
		_aim_on = a
		kit.aim(a, inp.pressed.get("aim", false))


func _facing_dir() -> Vector3:
	return Vector3(-sin(facing), 0.0, -cos(facing))


func _update_facing(delta: float, wish: Vector3) -> void:
	var dir := Vector3.ZERO
	if lock_target != null and is_instance_valid(lock_target):
		dir = lock_target.global_position - global_position
		dir.y = 0.0
	elif is_aiming():
		# Aim mode: the camera yaw drives the facing.
		facing = cam_yaw
		rotation.y = facing
		return
	elif wish.length() > 0.1:
		dir = wish
	if dir.length() > 0.01:
		facing = HeroMotion.turn_toward(facing, atan2(-dir.x, -dir.z), TURN_RATE * delta)
	rotation.y = facing


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)
