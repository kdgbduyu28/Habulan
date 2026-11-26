class_name Hero
extends CharacterBody3D
## Third-person hero controller: movement state machine. Combat lives in the kit (Task 11),
## hearts and stamina in Vitals. Origin is at the feet; the nose points toward -Z at facing 0.

signal died
signal hurt(quarters: int)
signal lid_returned

enum State { IDLE, MOVE, AIR, LEDGE, LADDER, PUSH, DODGE, ACT, HURT, DEAD }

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
const PUSH_REACH := 0.9
const INTERACT_REACH := 1.2
const ACT_SPEED_MULT := 0.4
const MASK_WORLD := 1
const LAYER_HERO := 2
const MASK_WORLD_ENEMY := 1 | 4
const MASK_INTERACT := 32

var hero_id: String = ""
var vitals: Vitals = Vitals.new()
## HeroKit (Task 11). Untyped so this file parses before it exists; always guard with `if kit:`.
var kit: Node = null
var input: HeroInput = null
var cam_yaw := 0.0
var interact_target: Node3D = null
var lock_target: Node3D = null
var state: State = State.IDLE
var last_safe := Vector3.ZERO
## Feet y when last on the floor; an air ledge grab can never reach beyond this ground.
var last_ground_y := 0.0
var facing := 0.0
var invulnerable := false

var layout: LevelLayout = null
var figure: Figure = null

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


func _init() -> void:
	collision_layer = LAYER_HERO
	collision_mask = MASK_WORLD_ENEMY
	floor_snap_length = 0.3
	_col.shape = _shape
	add_child(_col)
	_set_crawl(false, true)
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_INTERACT
	var ss := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = STAND_HEIGHT
	ss.shape = cap
	ss.position.y = STAND_HEIGHT * 0.5
	_sensor.add_child(ss)
	add_child(_sensor)
	var hb := Hurtbox.new()
	hb.name = "Hurtbox"
	hb.set_team("hero")
	hb.owner_node = self
	var hs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = RADIUS
	hcap.height = STAND_HEIGHT
	hs.shape = hcap
	hs.position.y = STAND_HEIGHT * 0.5
	hb.add_child(hs)
	add_child(hb)


func setup(id: String, lay: LevelLayout) -> void:
	hero_id = id
	layout = lay
	var def: Dictionary = Db.hero_def(id)
	_walk = float(def.get("speed_walk", 2.5))
	_run = float(def.get("speed_run", 5.5))
	vitals.taken_mult = float(def.get("damage_taken_mult", 1.0))
	if figure:
		figure.queue_free()
	figure = Figure.new()
	figure.name = "Figure"
	add_child(figure)
	figure.setup(Color(str(def.get("color", "#c8372d"))), STAND_HEIGHT)
	kit = _make_kit()
	last_safe = global_position if is_inside_tree() else position
	last_ground_y = last_safe.y


## HOOK (Task 11): construct the hero's HeroKit here (Totoy's kit for every id in Plan 1).
func _make_kit() -> Node:
	if kit != null and is_instance_valid(kit):
		kit.queue_free()
	var def: Dictionary = Db.hero_def(hero_id)
	var kind := str(def.get("kit", "totoy"))
	if hero_id != "totoy" or kind != "totoy":
		push_warning("Hero '%s': only Totoy's kit exists yet, using it as a fallback." % hero_id)
	var k := TotoyKit.new()
	k.name = "Kit"
	add_child(k)
	k.setup(self, def.get("kit_stats", {}))
	return k


func can_push_heavy() -> bool:
	return kit != null and kit.can_push_heavy()


## Applies damage. `info` is the Task 8 HitInfo (or null). When a kit exists its on_hit(info)
## decides: "none" lets the damage through; "block" and "timed" absorb it.
func take_damage(quarters: int, from_pos := Vector3.ZERO, info: Variant = null) -> void:
	if state == State.DEAD or _iframes > 0.0 or invulnerable or _invuln_t > 0.0:
		return
	if kit:
		var res: String = kit.on_hit(info)
		if res == "block" or res == "timed":
			return
	var taken := vitals.damage(quarters)
	hurt.emit(taken)
	if vitals.is_dead():
		_enter(State.DEAD)
		died.emit()
		return
	_invuln_t = INVULN_TIME
	var away := global_position - from_pos
	away.y = 0.0
	_knock = (away.normalized() if away.length() > 0.01 else -_facing_dir()) * 5.0
	_enter(State.HURT)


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


func _physics_process(delta: float) -> void:
	vitals.tick(delta)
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
			_ladder_step(delta, inp)
		State.HURT:
			velocity.x = _knock.x * (_state_t / HURT_TIME)
			velocity.z = _knock.z * (_state_t / HURT_TIME)
			_fall_only(delta, -1.0)
			if _state_t <= 0.0:
				_enter(State.IDLE)
		State.DODGE:
			velocity.x = _dodge_dir.x * DODGE_SPEED
			velocity.z = _dodge_dir.z * DODGE_SPEED
			_fall_only(delta, -1.0)
			if _state_t <= 0.0:
				_enter(State.IDLE)
		State.PUSH:
			_push_step(delta)
		_:
			_free_move(delta, inp)
	if is_on_floor():
		last_ground_y = global_position.y
	_update_safe(delta)


func is_crawling() -> bool:
	return _crawling


func _kill_tween() -> void:
	if _tween:
		_tween.kill()
		_tween = null


func _release_kit_holds() -> void:
	if not kit:
		return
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
	state = s
	match s:
		State.HURT:
			_state_t = HURT_TIME
		State.DODGE:
			_state_t = DODGE_TIME
			_iframes = DODGE_IFRAMES
		State.DEAD:
			velocity = Vector3.ZERO


## Gravity and slide only (HURT, DODGE, DEAD). `zero_h` >= 0 zeroes horizontal velocity.
func _fall_only(delta: float, zero_h: float) -> void:
	if zero_h >= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _free_move(delta: float, inp: HeroInput) -> void:
	_update_crawl()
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
	move_and_slide()

	if state != State.ACT:
		if not is_on_floor():
			state = State.AIR
		elif Vector3(velocity.x, 0.0, velocity.z).length() > 0.1:
			state = State.MOVE
		else:
			state = State.IDLE

	_update_front()
	if state == State.ACT:
		return
	if inp.pressed.get("dodge", false) and is_on_floor() and _try_dodge(wish):
		return
	if _try_ladder(wish):
		return
	var holding: bool = inp.held.get("interact", false)
	if holding and _try_push(wish):
		return
	if not holding and _ledge_cd <= 0.0 and inp.move.length() > 0.3 and _wants_ledge():
		_try_ledge()


## Forwards presses and held changes to the kit (all guarded; no kit means no-op).
func _forward_kit(inp: HeroInput) -> void:
	if not kit:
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
		kit.aim(a)


func _try_dodge(wish: Vector3) -> bool:
	var ok := false
	if kit:
		ok = kit.dodge()
	else:
		ok = vitals.spend(DODGE_COST)
	if not ok:
		return false
	_dodge_dir = wish.normalized() if wish.length() > 0.1 else _facing_dir()
	facing = atan2(-_dodge_dir.x, -_dodge_dir.z)
	rotation.y = facing
	_enter(State.DODGE)
	return true


func _facing_dir() -> Vector3:
	return Vector3(-sin(facing), 0.0, -cos(facing))


func _update_facing(delta: float, wish: Vector3) -> void:
	var dir := Vector3.ZERO
	if lock_target != null and is_instance_valid(lock_target):
		dir = lock_target.global_position - global_position
		dir.y = 0.0
	elif wish.length() > 0.1:
		dir = wish
	if dir.length() > 0.01:
		facing = HeroMotion.turn_toward(facing, atan2(-dir.x, -dir.z), TURN_RATE * delta)
	rotation.y = facing


# --- collider / crawl ---------------------------------------------------------------------


func _update_crawl() -> void:
	var want := false
	for a in _areas:
		if a.is_in_group("crawl"):
			want = true
			break
	if want != _crawling:
		_set_crawl(want)


func _set_crawl(on: bool, force := false) -> void:
	if on == _crawling and not force:
		return
	_crawling = on
	var h := CRAWL_HEIGHT if on else STAND_HEIGHT
	_shape.height = h
	_shape.radius = minf(RADIUS, h * 0.5)
	_col.position.y = h * 0.5
	if figure:
		figure.set_crouch(on)


# --- raycasts: front target, push, ledge ----------------------------------------------------


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func _update_front() -> void:
	interact_target = null
	var from := global_position + Vector3.UP * 0.5
	var hit := _ray(from, from + _facing_dir() * INTERACT_REACH)
	if not hit.is_empty() and hit.collider is PushableBlock:
		interact_target = hit.collider as Node3D
		_front_dist = from.distance_to(hit.position)
		_front_normal = hit.normal


func _try_push(wish: Vector3) -> bool:
	if interact_target == null or layout == null or wish.length() < 0.3:
		return false
	if _front_dist > PUSH_REACH:
		return false
	var gd := _grid_dir(wish)
	var into := Vector3(gd.x, 0.0, gd.z)
	if into.dot(-_front_normal) < 0.5:
		return false
	if not (interact_target as PushableBlock).try_push(gd, can_push_heavy(), layout):
		return false
	_push_dir = gd
	facing = atan2(-into.x, -into.z)
	rotation.y = facing
	_state_t = PushableBlock.PUSH_TIME
	_release_kit_holds()
	state = State.PUSH
	return true


static func _grid_dir(v: Vector3) -> Vector3i:
	if absf(v.x) > absf(v.z):
		return Vector3i(int(signf(v.x)), 0, 0)
	return Vector3i(0, 0, int(signf(v.z)))


## The hero walks along with the block at the block's own speed.
func _push_step(delta: float) -> void:
	var speed := (layout.cell if layout else 2.0) / PushableBlock.PUSH_TIME
	velocity.x = _push_dir.x * speed
	velocity.z = _push_dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if _state_t <= 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		state = State.IDLE


func _wants_ledge() -> bool:
	if state == State.AIR:
		return true
	return (state == State.MOVE or state == State.IDLE) and is_on_wall()


func _try_ledge() -> bool:
	var dir := _facing_dir()
	var foot := global_position
	var chest := foot + Vector3.UP * 0.8
	if _ray(chest, chest + dir * 0.6).is_empty():
		return false
	var top_from := foot + Vector3.UP * 1.4 + dir * 0.5
	var top := _ray(top_from, top_from + Vector3.DOWN * 2.0)
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return false
	if (top.collider as Node).is_in_group("no_ledge"):
		return false
	var top_y: float = top.position.y
	var ref_y := foot.y
	if state == State.AIR:
		ref_y = minf(foot.y, last_ground_y)
	if not HeroMotion.ledge_climbable(ref_y, top_y):
		return false
	var dest: Vector3 = top.position + dir * 0.1
	if not _fits_at(dest):
		return false
	_start_ledge(dest)
	return true


## Whether a standing capsule rests clear of the world with its feet at `feet`.
func _fits_at(feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS - 0.03
	cap.height = STAND_HEIGHT
	var p := PhysicsShapeQueryParameters3D.new()
	p.shape = cap
	p.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.06))
	p.collision_mask = MASK_WORLD
	p.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(p, 1).is_empty()


func _start_ledge(dest: Vector3) -> void:
	_release_kit_holds()
	state = State.LEDGE
	velocity = Vector3.ZERO
	_ledge_cd = 0.4
	_kill_tween()
	var up := Vector3(global_position.x, dest.y + 0.02, global_position.z)
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "global_position", up, LEDGE_TIME * 0.55)
	_tween.tween_property(self, "global_position", dest + Vector3.UP * 0.02, LEDGE_TIME * 0.45)
	_tween.finished.connect(_on_ledge_done)


func _on_ledge_done() -> void:
	if state == State.LEDGE:
		velocity = Vector3.ZERO
		state = State.IDLE


# --- ladder -----------------------------------------------------------------------------------


func _try_ladder(wish: Vector3) -> bool:
	if _ladder_cd > 0.0 or wish.length() < 0.3:
		return false
	for a in _areas:
		if not a.is_in_group("ladder"):
			continue
		var top_y: float = float(a.get_meta("top_y", 0.0))
		if global_position.y >= top_y - 0.3:
			continue
		var up_dir := _ladder_dir(a)
		if wish.normalized().dot(up_dir) <= 0.7:
			continue
		_ladder = a
		# Step onto the ladder face (just inside the cell, on the entry side).
		var cell := layout.cell if layout else 2.0
		var c := a.global_position
		var along := (global_position - c).dot(up_dir)
		var want_along := -(cell * 0.5 - 0.5)
		global_position += up_dir * (want_along - along)
		facing = atan2(-up_dir.x, -up_dir.z)
		rotation.y = facing
		velocity = Vector3.ZERO
		_release_kit_holds()
		state = State.LADDER
		return true
	return false


func _ladder_step(_delta: float, inp: HeroInput) -> void:
	if _ladder == null or not is_instance_valid(_ladder) or not _areas.has(_ladder):
		_leave_ladder()
		return
	if inp.pressed.get("jump", false):
		velocity = -_facing_dir() * 2.5 + Vector3.UP * 4.0
		_leave_ladder(State.AIR)
		return
	var top_y: float = float(_ladder.get_meta("top_y", 0.0))
	velocity = Vector3(0.0, -inp.move.y * LADDER_SPEED, 0.0)
	move_and_slide()
	rotation.y = facing
	if global_position.y >= top_y and inp.move.y < 0.0:
		_step_off_top(top_y)
	elif is_on_floor() and inp.move.y > 0.0:
		_leave_ladder()


## Direction you face going up, from the ladder's `dir` meta (n = -Z, s = +Z, e = +X, w = -X).
static func _ladder_dir(a: Node) -> Vector3:
	match str(a.get_meta("dir", "n")):
		"s":
			return Vector3(0, 0, 1)
		"e":
			return Vector3(1, 0, 0)
		"w":
			return Vector3(-1, 0, 0)
	return Vector3(0, 0, -1)


## At the top: walk one cell from the ladder's centre along `dir` onto the platform. If there
## is no floor there, just stop at the top. Climbing down from the top stays unsupported (the
## hero has to jump off or walk away).
func _step_off_top(top_y: float) -> void:
	var dir := _ladder_dir(_ladder)
	var cell := layout.cell if layout else 2.0
	var c := _ladder.global_position
	var dest := Vector3(c.x, top_y, c.z) + dir * cell
	var down := _ray(dest + Vector3.UP * 0.6, dest + Vector3.DOWN * 1.0)
	_leave_ladder()
	if down.is_empty() or not _fits_at(down.position):
		global_position.y = top_y
		return
	var land: Vector3 = down.position + Vector3.UP * 0.02
	_release_kit_holds()
	state = State.LEDGE
	velocity = Vector3.ZERO
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "global_position", Vector3(global_position.x, land.y, global_position.z), 0.1)
	_tween.tween_property(self, "global_position", land, 0.3)
	_tween.finished.connect(_on_ledge_done)


func _leave_ladder(next: State = State.IDLE) -> void:
	_ladder = null
	_ladder_cd = 0.5
	state = next


# --- safe ground --------------------------------------------------------------------------------


func _update_safe(delta: float) -> void:
	_safe_t += delta
	if _safe_t < SAFE_INTERVAL or layout == null or not is_on_floor():
		return
	_safe_t = 0.0
	var under := _ray(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.6)
	if under.is_empty() or not (under.collider is StaticBody3D) or under.collider is PushableBlock:
		return
	var col := floori(global_position.x / layout.cell)
	var row := floori(global_position.z / layout.cell)
	var c: Dictionary = layout.cell_at(col, row)
	if not c.is_empty() and str(c.piece) == "floor":
		last_safe = layout.world_pos(col, row)
