class_name Hero
extends CharacterBody2D
## The playable hero: run, jump (coyote + buffer + early-release cut), crouch, drop through
## one-way platforms (crouch + jump), aim, HP and hits. Origin = feet centre.
##
## Hook for Task 9: add a HeroKit node as a child and assign it to `kit`. Every physics
## frame Hero calls kit.update_input(shoot_held: bool, skill_pressed: bool,
## special_pressed: bool, delta: float) if the kit has that method. Presses are edge-detected
## here (touch uses Input.action_press, which makes no InputEvents).

signal died
signal hp_changed(hp: float, max_hp: float)

const GRAVITY := 2200.0
const JUMP_VELOCITY := -820.0
const MAX_FALL := 1500.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const JUMP_CUT := 0.5
const STAND_SIZE := Vector2(40, 88)
const CROUCH_SIZE := Vector2(40, 52)
const DROP_TIME := 0.3
const HIT_INVULN := 1.0
const RESPAWN_INVULN := 2.0
const KNOCKBACK := Vector2(260, -300)
const KNOCK_TIME := 0.2

var hero_id := ""
var rig: Rig
var kit: Node
var stats: StatBlock
var max_hp := 100.0
var hp := 100.0
var move_speed := 300.0
var facing := 1
var aim := Vector2.RIGHT
var crouching := false
var dead := false
var invuln := 0.0
## Task 9 hooks (set by the HeroKit): incoming damage multiplier (Patintero Line = 0.5),
## seconds left in which hits from in front are ignored (Shield Bash), and a scripted dash.
var damage_taken_mult := 1.0
var block_front_t := 0.0
var dash_t := 0.0
var dash_vx := 0.0
## Horizontal clamp, set by the Stage from the camera each frame.
var min_x := -INF
var max_x := INF

var _shape: RectangleShape2D
var _shape_node: CollisionShape2D
var _coyote := 0.0
var _jump_buf := 0.0
var _knock_t := 0.0
var _drop_body: Node
var _drop_t := 0.0
var _anim := ""
var _prev := {}


func _init() -> void:
	collision_layer = 1 << 1  # hero
	collision_mask = 1 << 0   # world
	_shape = RectangleShape2D.new()
	_shape.size = STAND_SIZE
	_shape_node = CollisionShape2D.new()
	_shape_node.shape = _shape
	_shape_node.position = Vector2(0, -STAND_SIZE.y * 0.5)
	add_child(_shape_node)
	z_index = 1


## Builds the rig and takes HP / speed from the stats (default: Game.stats(id)).
func setup(id: String, p_stats: StatBlock = null) -> void:
	hero_id = id
	stats = p_stats if p_stats != null else Game.stats(id)
	max_hp = stats.max_hp
	hp = max_hp
	move_speed = float(Db.hero_def(id).get("base", {}).get("move_speed", 300)) * (1.0 + stats.move_speed)
	rig = Rig.build(id)
	rig.name = "Rig"
	add_child(rig)
	hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	invuln = maxf(invuln - delta, 0.0)
	_knock_t = maxf(_knock_t - delta, 0.0)
	block_front_t = maxf(block_front_t - delta, 0.0)
	dash_t = maxf(dash_t - delta, 0.0)
	_update_drop(delta)
	_blink()
	if dead:
		velocity = Vector2.ZERO
		return

	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	var jump_down := Input.is_action_pressed("jump")
	var jump_pressed: bool = jump_down and not _prev.get("jump", false)
	_jump_buf = JUMP_BUFFER if jump_pressed else maxf(_jump_buf - delta, 0.0)

	crouching = on_floor and Input.is_action_pressed("crouch")
	_set_crouch_shape(crouching)

	var dir := Input.get_axis("move_left", "move_right")
	if _knock_t <= 0.0:
		velocity.x = dash_vx if dash_t > 0.0 else (0.0 if crouching else dir * move_speed)
		if dir != 0.0 and dash_t <= 0.0:
			facing = 1 if dir > 0.0 else -1

	# Crouch + jump while standing on a one-way platform drops through it.
	if _jump_buf > 0.0 and crouching and _drop_through():
		_jump_buf = 0.0
	elif _jump_buf > 0.0 and _coyote > 0.0 and not crouching:
		velocity.y = JUMP_VELOCITY
		_jump_buf = 0.0
		_coyote = 0.0
	if not jump_down and _prev.get("jump", false) and velocity.y < 0.0:
		velocity.y *= JUMP_CUT

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	move_and_slide()
	global_position.x = clampf(global_position.x, min_x, max_x)

	_update_aim(on_floor)
	_update_anim()
	_forward_to_kit(delta)
	_prev["jump"] = jump_down


## Damage after defence. Ignored while invulnerable or dead. Knocks the hero back from from_x.
func take_hit(amount: float, from_x: float) -> void:
	if dead or invuln > 0.0:
		return
	if block_front_t > 0.0 and (from_x - global_position.x) * float(facing) >= 0.0:
		return  # Shield Bash: hits from the front bounce off
	hp = maxf(hp - CombatMath.mitigate(amount, stats.defence if stats != null else 0.0) * damage_taken_mult, 0.0)
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		kill()
		return
	invuln = HIT_INVULN
	var away := 1.0 if global_position.x >= from_x else -1.0
	velocity = Vector2(KNOCKBACK.x * away, KNOCKBACK.y)
	_knock_t = KNOCK_TIME
	if rig != null:
		rig.play("hurt")
		_anim = "hurt"


## Hook for kits: a horizontal dash at vx px/s for `time` seconds (overrides run input).
func start_dash(vx: float, time: float) -> void:
	dash_vx = vx
	dash_t = time


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


## Dies once (HP out or fell into a gap); further calls do nothing until respawn().
func kill(play_anim := true) -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	dash_t = 0.0
	block_front_t = 0.0
	damage_taken_mult = 1.0
	if rig != null and play_anim:
		rig.play("die")
		_anim = "die"
	died.emit()


## Hook for Task 11: stands the hero up at pos with full HP and 2 s of invulnerability.
func respawn(pos: Vector2) -> void:
	dead = false
	global_position = pos
	velocity = Vector2.ZERO
	hp = max_hp
	invuln = RESPAWN_INVULN
	dash_t = 0.0
	block_front_t = 0.0
	damage_taken_mult = 1.0
	_knock_t = 0.0
	_coyote = 0.0
	_jump_buf = 0.0
	_anim = ""
	hp_changed.emit(hp, max_hp)
	if rig != null:
		rig.set_flash(0.0)
		rig.play("idle")


func is_invulnerable() -> bool:
	return invuln > 0.0


func _set_crouch_shape(on: bool) -> void:
	var size := CROUCH_SIZE if on else STAND_SIZE
	if _shape.size != size:
		_shape.size = size
		_shape_node.position = Vector2(0, -size.y * 0.5)


func _drop_through() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as Node
		if body != null and body.is_in_group("one_way") and c.get_normal().y < -0.7:
			_drop_body = body
			_drop_t = DROP_TIME
			add_collision_exception_with(body)
			return true
	return false


func _update_drop(delta: float) -> void:
	if _drop_body == null:
		return
	_drop_t -= delta
	if _drop_t <= 0.0:
		if is_instance_valid(_drop_body):
			remove_collision_exception_with(_drop_body)
		_drop_body = null


func _update_aim(on_floor: bool) -> void:
	if Input.is_action_pressed("aim_up"):
		aim = Vector2.UP
	elif not on_floor and Input.is_action_pressed("crouch"):
		aim = Vector2.DOWN
	else:
		aim = Vector2(facing, 0)
	if rig != null:
		rig.set_facing(facing)


func _update_anim() -> void:
	if rig == null or _knock_t > 0.0:
		return
	var s := "idle"
	if crouching:
		s = "crouch"
	elif not is_on_floor():
		s = "jump" if velocity.y < 0.0 else "fall"
	elif absf(velocity.x) > 10.0:
		s = "run"
	if s != _anim:
		_anim = s
		rig.play(s)


func _blink() -> void:
	if rig == null or dead:
		return
	var a := 0.45 if invuln > 0.0 and int(invuln * 14.0) % 2 == 0 else 1.0
	rig.tint(Color(1, 1, 1, a))


func _forward_to_kit(delta: float) -> void:
	if kit == null or not kit.has_method("update_input"):
		return
	var skill_down := Input.is_action_pressed("skill")
	var special_down := Input.is_action_pressed("special")
	kit.update_input(Input.is_action_pressed("shoot"),
		skill_down and not _prev.get("skill", false),
		special_down and not _prev.get("special", false), delta)
	_prev["skill"] = skill_down
	_prev["special"] = special_down
