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
## A dodge pressed this long before the hero is free (hurt, landing, still rolling) still comes.
const BLOWN_TIME := 1.5
const SLIDE_OFF := 5.0
const SLIP_REACH := 5.0
const DODGE_BUFFER := 0.15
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
## Sprint: Dodge kept held after a dodge. Stamina per second; a jump is held to running speed, so
## gaps stay as wide as the levels mean them to be.
const SPRINT_MULT := 1.36
const SPRINT_ACCEL := 12.0
const SPRINT_DRAIN := 14.0
## An attack this soon after a dodge is a dodge attack.
const DODGE_ATTACK_TIME := 0.5  # on touch a heavy is only a heavy after PressClassifier.HOLD
const LAND_SOFT := 3.0
const LAND_HARD := 9.0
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
## The last blow that got through (null for one without a HitInfo).
var hurt_by: HitInfo = null
## What it was when no one dealt it ("fall", "corruption"); FallTips reads both.
var hurt_by_what := ""
var state: State = State.IDLE
## Sprinting now (Dodge held since the last dodge, stamina left, moving).
var sprinting := false
## Seconds left in which an attack counts as coming out of a dodge.
var dodge_attack_t := 0.0
var last_safe := Vector3.ZERO
## Feet y when last on the floor; an air ledge grab can never reach beyond this ground.
var last_ground_y := 0.0
var facing := 0.0
## What a conveyor under the feet adds this frame (m/s); it sets it again every frame.
var drift := Vector3.ZERO
## The wind this frame (m/s), on the ground and in the air; wind zones add to it every frame.
var wind := Vector3.ZERO
## Above 0 for a while after the wind had hold of the hero: a fall now is the wind's.
var blown_t := 0.0
## Enemies the last roll went through and the hero is not yet clear of.
var _passing: Array = []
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
var _dodge_buf := 0.0
var _safe_t := 0.0
var _state_t := 0.0
var _invuln_t := 0.0
var _ledge_cd := 0.0
var _ladder_cd := 0.0
var _ladder: Area3D = null
var _push_dir := Vector3i.ZERO
var _dodge_dir := Vector3.ZERO
var _dodge_clip := "dodge"
## Dodge has stayed down since the last dodge began.
var _sprint_armed := false
## An attack pressed mid-dodge, played as it ends: "", "light" or "heavy".
var _dodge_queue := ""
## The step a swing takes: velocity now, and how fast it dies away.
var _step_in := Vector3.ZERO
var _step_in_decay := 0.0
var _fall_v := 0.0
var _airborne := false
var _last_flat := Vector3.ZERO
var _hurt_flip := false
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
	# The body moves on physics ticks: draw it in between them. The figure animates per frame.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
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
	figure.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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


## "The last wall" has been used since the hero last came back.
var _stood := false


## Applies damage. `info` is the Task 8 HitInfo (or null). When a kit exists its on_hit(info)
## decides: "none" lets the damage through; "block" and "timed" absorb it.
func take_damage(quarters: int, from_pos := Vector3.ZERO, info: Variant = null) -> void:
	if state == State.DEAD or _iframes > 0.0 or invulnerable or _invuln_t > 0.0:
		return
	if ward_hits > 0 and ward_time > 0.0 and not (info is HitInfo and (info as HitInfo).unblockable):
		ward_hits -= 1  # the ward salt takes the hit
		Audio.sfx("block", 1.2)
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
			figure.kick(Vector3.BACK, 0.25)
		if res == "timed":
			Audio.sfx("timed_block")
			Audio.sfx("timed_ring")
			Audio.duck(8.0, 0.7)
			var lv := _level()
			if lv != null:
				lv.hit_stop(Feedback.TIMED_STOP)
				lv.sparks(global_position + Vector3.UP * 0.9 + _facing_dir() * 0.5, Feedback.GOLD)
			return
		if res == "block":
			Audio.sfx("block")
			return
	drop_carried()
	var had := vitals.quarters
	var taken := vitals.damage(quarters)
	if vitals.is_dead() and not _stood and kit != null and kit.has_move("last_stand"):
		_stood = true  # the skill "The last wall"
		vitals.quarters = 1
		taken = had - 1
		Audio.sfx("timed_ring")
		var wall := _level()
		if wall != null:
			wall.sparks(global_position + Vector3.UP * 0.9, Feedback.GOLD)
	hurt_by = info as HitInfo
	if hurt_by != null:
		hurt_by_what = ""
	hurt.emit(taken)
	if taken > 0 and not vitals.is_dead():
		Audio.sfx("hurt")  # a death plays Level's death sound instead
	if taken > 0:
		var lv := _level()
		if lv != null:
			var by: Object = (info as HitInfo).attacker if info is HitInfo else null
			var dive := is_instance_valid(by) and (by is Aswang or by is DuwendeKing)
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
	_stood = false
	vitals.refill()
	global_position = pos
	last_ground_y = pos.y
	velocity = Vector3.ZERO
	_invuln_t = INVULN_TIME
	_enter(State.IDLE)
	if figure != null:
		figure.settle()
	reset_physics_interpolation()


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
	blown_t = maxf(0.0, blown_t - delta)
	_ladder_cd = maxf(0.0, _ladder_cd - delta)
	_state_t = maxf(0.0, _state_t - delta)
	dodge_attack_t = maxf(0.0, dodge_attack_t - delta)
	var inp: HeroInput = input if input != null else _zero_input
	_dodge_buf = DODGE_BUFFER if inp.pressed.get("dodge", false) else maxf(0.0, _dodge_buf - delta)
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
			var v := DODGE_SPEED * loadout.dodge_mult * HeroMotion.dodge_curve(1.0 - _state_t / DODGE_TIME)
			if is_on_floor() and _deadly_drop(_dodge_dir):
				v = 0.0
			velocity.x = _dodge_dir.x * v
			velocity.z = _dodge_dir.z * v
			_fall_only(delta, -1.0)
			if inp.pressed.get("attack_light", false):
				_dodge_queue = "light"
			elif inp.pressed.get("attack_heavy", false):
				_dodge_queue = "heavy"
			if not inp.held.get("dodge", false):
				_sprint_armed = false
			if _state_t <= 0.0:
				_end_dodge()
		State.PUSH:
			traversal.tick_push(delta)
		State.RIDE:
			_animate()  # start_ride's tween moves the body
			return
		_:
			_free_move(delta, inp)
	drift = Vector3.ZERO
	wind = Vector3.ZERO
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
			figure.lean(0.0, 0.0)
			return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_lean_body(flat)
	figure.locomote(HeroAnim.state_for(self), flat.length())


## Leans into speed, turns and hard stops.
func _lean_body(flat: Vector3) -> void:
	var speed := flat.length()
	var pitch := 0.0
	var roll := 0.0
	if state == State.MOVE or state == State.IDLE:
		if lock_target != null and is_instance_valid(lock_target):
			var side := basis.inverse() * flat
			roll = -side.x * 0.025
			pitch = side.z * 0.015
		else:
			pitch = -0.22 if sprinting else -0.012 * speed
			if speed > 2.0 and _last_flat.length() > 2.0:
				var turn := wrapf(atan2(-flat.x, -flat.z) - atan2(-_last_flat.x, -_last_flat.z), -PI, PI)
				roll = clampf(turn / get_physics_process_delta_time() * speed * 0.012, -0.3, 0.3)
			if speed < _last_flat.length() - 0.2 and _last_flat.length() > 2.0:
				pitch = 0.16  # braking: the weight stays back
	_last_flat = flat
	figure.lean(pitch, roll)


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
	_step_in = Vector3.ZERO
	if s != State.IDLE and s != State.MOVE and s != State.AIR and s != State.ACT:
		sprinting = false
		if s != State.DODGE:
			_sprint_armed = false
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
			_hurt_flip = not _hurt_flip
			figure.play_over("hurt" if _hurt_flip else "hurt_b", HURT_TIME)
			figure.kick(basis.inverse() * _knock.normalized(), 0.45)
		State.DODGE:
			figure.play_over(_dodge_clip, DODGE_TIME)
			figure.squash(0.22)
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
	_tick_sprint(delta, inp, speed)
	if sprinting:
		speed = _run * SPRINT_MULT if is_on_floor() else _run
	if _crawling:
		speed = minf(speed, _walk)
	if state == State.ACT:
		speed *= ACT_SPEED_MULT
	if is_aiming():
		speed *= AIM_SPEED_MULT
	var target := wish.normalized() * speed if speed > 0.0 else Vector3.ZERO
	var accel := GROUND_ACCEL if is_on_floor() else AIR_ACCEL
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if sprinting and is_on_floor() and h.length() >= _run * 0.95:
		accel = SPRINT_ACCEL + 26.0 * (1.0 - clampf(h.normalized().dot(wish.normalized()), 0.0, 1.0))
	h = h.move_toward(target, accel * delta)
	velocity.x = h.x
	velocity.z = h.z

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if _jump_buf > 0.0 and _coyote > 0.0 and not _crawling and state != State.ACT:
		velocity.y = JUMP_VELOCITY
		h = h.limit_length(_run)
		velocity.x = h.x
		velocity.z = h.z
		_take_off()
		_coyote = 0.0
		_jump_buf = 0.0
		floor_snap_length = 0.0
	elif is_on_floor():
		floor_snap_length = 0.3

	_update_facing(delta, wish)
	if not is_on_floor():
		_airborne = true
		_fall_v = -velocity.y
	var extra := _tick_step_in(delta) + (drift if is_on_floor() else Vector3.ZERO) + _blown(wish) + _off_heads() + _clear_bodies()
	velocity += extra
	move_and_slide()
	velocity -= extra
	if _airborne and is_on_floor():
		_airborne = false
		_touch_down()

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
	if _dodge_buf > 0.0 and is_on_floor():
		_dodge_buf = 0.0
		if traversal.try_dodge(wish):  # also out of a swing: the kit lets go of it
			return
	if state == State.ACT:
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


## Footsteps on the floor: when the figure's foot lands, or by the clock (Footsteps) without one.
func _tick_steps(delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z).length()
	if not is_on_floor() or flat <= 0.5:
		_step_t = Footsteps.RUN_GAP  # the first step of a new walk sounds soon
		return
	_step_t += delta
	var fell := false
	if figure != null and figure.is_model():
		fell = figure.foot_fell() and _step_t > 0.12
	else:
		fell = Footsteps.due(_step_t, flat > (_walk + _run) * 0.5)
	if not fell:
		return
	_step_t = 0.0
	var ground := Footsteps.surface(layout, global_position)
	Audio.sfx("step_" + ground, 0.95 if sprinting else 1.0, 0.1, Footsteps.loudness(flat, _crawling))
	if sprinting:
		_dust(3)


## Keeps `sprinting` true while Dodge stays held after a dodge and there is stamina to burn.
func _tick_sprint(delta: float, inp: HeroInput, speed: float) -> void:
	if not inp.held.get("dodge", false):
		_sprint_armed = false
	var was := sprinting
	sprinting = _sprint_armed and speed > 0.0 and state != State.ACT and not _crawling \
			and not is_aiming() and not _guard_on and lock_target == null
	if sprinting and is_on_floor() and not vitals.drain(SPRINT_DRAIN * delta):
		sprinting = false
		_sprint_armed = false  # winded: it takes a new dodge
	if was and not sprinting and speed <= 0.0 and is_on_floor():
		Audio.sfx("skid", 1.0, 0.1, -4.0)
		_dust(6)


## The dodge runs out: into a sprint, a queued attack, or a stop.
func _end_dodge() -> void:
	_enter(State.IDLE)
	dodge_attack_t = DODGE_ATTACK_TIME
	var q := _dodge_queue
	_dodge_queue = ""
	if q == "" or kit == null or carrying != null:
		return
	if q == "light":
		kit.light()
	else:
		kit.heavy()


## Sets up a dodge along `dir` (HeroTraversal.try_dodge). Locked on, the hero keeps facing the
## target and rolls sideways or back; otherwise they turn into the roll.
func begin_dodge(dir: Vector3) -> void:
	_dodge_dir = dir
	_dodge_queue = ""
	_dodge_clip = "dodge"
	if lock_target != null and is_instance_valid(lock_target):
		_dodge_clip = HeroAnim.dodge_for(dir, facing)
	else:
		turn_to(atan2(-dir.x, -dir.z))
	_slip_past()
	_enter(State.DODGE)
	_sprint_armed = true
	_dust(6)


## Faces `yaw` at once; the figure swivels there over a few frames.
func turn_to(yaw: float) -> void:
	if figure != null and is_instance_valid(figure):
		figure.twist(wrapf(yaw - facing, -PI, PI))
	facing = wrapf(yaw, -PI, PI)
	rotation.y = facing


## A swing's step: about `dist` m along `dir` over `time`, ended by a foe, a wall or an edge.
func step_in(dir: Vector3, dist: float, time: float) -> void:
	if not is_on_floor() or time <= 0.0:
		return
	_step_in = dir * (2.0 * dist / time)
	_step_in_decay = _step_in.length() / time


func _tick_step_in(delta: float) -> Vector3:
	if _step_in == Vector3.ZERO:
		return Vector3.ZERO
	var v := _step_in
	_step_in = _step_in.move_toward(Vector3.ZERO, _step_in_decay * delta)
	if not is_on_floor() or not _safe_ahead(v.normalized()):
		_step_in = Vector3.ZERO
		return Vector3.ZERO
	return v


## Floor to stand on, no water and nobody in the way just ahead along `dir`.
func _safe_ahead(dir: Vector3) -> bool:
	var at := global_position + dir * (RADIUS + 0.25)
	if _ray(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5).is_empty():
		return false
	if layout != null:
		var cell := layout.cell_at(floori(at.x / layout.cell), floori(at.z / layout.cell))
		if str(cell.get("piece", "")) == "water":
			return false
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is Node3D and (n as Node3D).global_position.distance_to(at) < 0.7:
			return false
	return true


## A roll slips past ordinary enemies, so a hero in a corner can always get out. Bosses still block.
func _slip_past() -> void:
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or _passing.has(e) or LayoutValidator.is_boss(e.kind) \
				or e.global_position.distance_to(global_position) > SLIP_REACH:
			continue
		add_collision_exception_with(e)
		_passing.append(e)


## After the roll the bodies turn solid again one by one, each once it is clear of the hero. One
## still inside is what this pushes the hero out of (never over a deadly edge).
func _clear_bodies() -> Vector3:
	var out := Vector3.ZERO
	for i in range(_passing.size() - 1, -1, -1):
		var e: Variant = _passing[i]
		if not is_instance_valid(e):
			_passing.remove_at(i)
			continue
		var foe := e as Enemy
		var off := global_position - foe.global_position
		off.y = 0.0
		if off.length() > RADIUS + 0.25 * foe.size_mult + 0.05 or not foe.is_alive():
			remove_collision_exception_with(foe)
			_passing.remove_at(i)
		else:
			out += off.normalized() if off.length() > 0.05 else _dodge_dir
	if out.length() < 0.05 or _deadly_drop(out.normalized()):
		return Vector3.ZERO
	return out.normalized() * SLIDE_OFF


## Nobody stands on an enemy's head: small ones can't reach up there, so it would be a safe seat.
## The hero slides off, away from its middle (backward from dead centre).
func _off_heads() -> Vector3:
	if not is_on_floor():
		return Vector3.ZERO
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var under := c.get_collider() as Enemy
		if under == null or c.get_normal().y < 0.5:
			continue
		var out := global_position - under.global_position
		out.y = 0.0
		if out.length() < 0.05:
			out = Vector3(sin(facing), 0.0, cos(facing))
		return out.normalized() * SLIDE_OFF
	return Vector3.ZERO


## What the wind does to the hero this frame. Standing firm or busy with a blow, they hold at the
## brink of a deadly drop; only somebody walking can be blown over it.
func _blown(wish: Vector3) -> Vector3:
	if wind.length() < 0.05:
		return Vector3.ZERO
	blown_t = BLOWN_TIME
	if is_on_floor() and (wish.length() < 0.2 or state == State.ACT) and _deadly_drop(wind.normalized()):
		return Vector3.ZERO
	return wind


## A step along `dir` would go into water or the void: a roll stops there. Lower ground is fine.
func _deadly_drop(dir: Vector3) -> bool:
	var at := global_position + dir * (RADIUS + 0.3)
	var hit := _ray(at + Vector3.UP * 0.9, at + Vector3.DOWN * 12.0)
	if hit.is_empty():
		return true
	if layout == null or (hit.position as Vector3).y > global_position.y - 0.6:
		return false
	var cell := layout.cell_at(floori(at.x / layout.cell), floori(at.z / layout.cell))
	return str(cell.get("piece", "")) == "water"


func _take_off() -> void:
	Audio.sfx("jump")
	if figure != null:
		figure.squash(-0.14)
		figure.play_soft("jump_start", 1.6)
		figure.seek_soft(0.3)


## Feet on the ground again: the harder the fall, the deeper the bend and the louder the thud.
func _touch_down() -> void:
	if _fall_v < LAND_SOFT:
		return
	var k := clampf(inverse_lerp(LAND_SOFT, LAND_HARD, _fall_v), 0.0, 1.0)
	Audio.sfx("land", 1.1 - 0.2 * k, 0.08, lerpf(-12.0, -2.0, k))
	Audio.sfx("step_" + Footsteps.surface(layout, global_position))
	if figure != null:
		figure.squash(0.08 + 0.2 * k)
		if k > 0.35 and (state == State.AIR or state == State.IDLE):
			figure.play_soft("land", 1.5)
	if k > 0.3:
		_dust(4 + int(6.0 * k))


func _dust(count: int) -> void:
	var lv := _level()
	if lv != null:
		lv.dust(global_position, count)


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
