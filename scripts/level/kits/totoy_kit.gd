class_name TotoyKit
extends HeroKit
## Totoy: arnis stick (three-hit chains over several routes, overhead heavy), trash-can lid (guard, timed-block counter,
## shield bash) and lid throw (skill). The stick and lid are HeroProps on the figure's hands;
## each action plays its Figure clip fitted to the action time.

const HIT_START := 0.35  ## fraction of a move's time before its hitbox opens
const HIT_LENGTH := 0.4  ## fraction of a move's time the hitbox stays open
const BUFFER_WINDOW := 0.12  ## a press this close to the move's end is queued
const KNOCK := 3.0
const NO_GUARD_AGE := 99.0
## The chain's routes: every opener differs from every finisher, so no swing plays twice running.
const ROUTES := [
	["slice", "diag", "spin"], ["stab", "slice", "chop"], ["diag", "kick", "dual"],
	["chop", "stab", "big_slice"], ["punch", "diag", "chop"], ["slice", "stab", "dual"],
]
const CHAIN_RESET := 0.85
const CHAIN_PAUSE := 0.5
## Move -> [figure state, step forward in m, what draws the ribbon]. The heavy moves are at the end.
const MOVES := {
	"slice": ["atk_slice", 0.35, "stick"], "diag": ["atk_diag", 0.35, "stick"],
	"stab": ["atk_stab", 0.6, "stick"], "chop": ["atk_chop", 0.45, "stick"],
	"kick": ["atk_kick", 0.5, "foot"], "punch": ["atk_punch", 0.4, ""],
	"spin": ["atk_spin", 0.6, "stick"], "dual": ["atk_dual_slice", 0.6, "stick"],
	"big_slice": ["atk_big_slice", 0.7, "stick"], "slam": ["atk_big_chop", 0.6, "stick"],
	"dash": ["atk_big_stab", 1.6, "stick"], "riposte": ["atk_dual_stab", 0.9, "stick"],
	"air": ["atk_chop", 0.0, "stick"], "bash": ["bash", 0.7, ""],
	"counter": ["atk_big_slice", 0.8, "stick"], "heavy": ["attack_heavy", 0.5, "stick"],
	"heavy_spin": ["atk_spin", 0.6, "stick"],
}
const TRAIL := Color(1.0, 0.93, 0.75, 0.6)
const TRAIL_BIG := Color(1.0, 0.72, 0.35, 0.8)
const LID_HAND := Vector3(0.0, 0.8, 0.0)

var _chain := ComboBook.new(ROUTES, CHAIN_RESET, CHAIN_PAUSE, "slam")
var _heavies := 0
var _last_move := ""
var _clock := 0.0
var _busy_t := 0.0
var _want_guard := false
var _guard_age := NO_GUARD_AGE
var _break_t := 0.0
var _counter_t := 0.0
var _buffer := ""
var _lid: Lid = null

var _hitbox: Hitbox = null
var _fire_in := -1.0
var _fire_info: HitInfo = null
var _fire_len := 0.0

## The lid in Totoy's left hand (HeroProps "lid"): hidden while the thrown lid flies.
var _lid_held: Node3D = null


func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	super.setup(p_hero, p_stats)
	_hitbox = Hitbox.new()
	_hitbox.name = "MeleeHitbox"
	_hitbox.set_team("hero")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.0, 1.2)
	shape.shape = box
	_hitbox.add_child(shape)
	_hitbox.position = Vector3(0.0, 0.8, -1.2)
	add_child(_hitbox)
	_build_props()


func _build_props() -> void:
	if hero == null:
		return
	var p: Variant = hero.props.get("lid")
	_lid_held = p as Node3D if p is Node3D else null


static func _make_lid_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.28
	cm.height = 0.05
	mi.mesh = cm
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)  # disc faces -Z
	mi.material_override = Toon.material(Color("#9aa3ab"))
	return mi


func _exit_tree() -> void:
	if _lid != null and is_instance_valid(_lid):
		_lid.queue_free()
	_lid = null


# --- state ----------------------------------------------------------------------------------


func busy() -> bool:
	return _busy_t > 0.0


func can_push_heavy() -> bool:
	return true


func button_labels() -> Dictionary:
	return {"guard": "Guard", "skill": "Lid"}


## True while the thrown lid is out (the HUD greys its chip).
func lid_out() -> bool:
	return is_instance_valid(_lid)


func is_guarding() -> bool:
	return _want_guard and not is_instance_valid(_lid) and _break_t <= 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	_guard_age += delta
	_break_t = maxf(0.0, _break_t - delta)
	_counter_t = maxf(0.0, _counter_t - delta)
	if hero == null:
		return
	if _busy_t > 0.0 and _interrupted():
		_cancel_action()
		return
	if _fire_in >= 0.0:
		_fire_in -= delta
		if _fire_in < 0.0:
			_hitbox.fire(_fire_info, _fire_len)
			_fire_in = -1.0
			if _last_move.begins_with("heavy") and has_move("quake"):
				_quake(_fire_info)
	if _busy_t > 0.0:
		_busy_t = maxf(0.0, _busy_t - delta)
		if _busy_t <= 0.0:
			_run_buffer()


## The Hero left a free state (hurt, rolling, climbing...) mid-action.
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
	if trail != null:
		trail.stop()
	if _hitbox != null:
		_hitbox.cancel()


func _run_buffer() -> void:
	var b := _buffer
	_buffer = ""
	match b:
		"light":
			light()
		"heavy":
			heavy()


func _forward() -> Vector3:
	return Vector3(-sin(hero.facing), 0.0, -cos(hero.facing))


## Queues a press made near the end of the current move. Returns true when busy.
func _defer(kind: String) -> bool:
	if _busy_t <= 0.0:
		return false
	if _busy_t <= BUFFER_WINDOW:
		_buffer = kind
	return true


# --- attacks --------------------------------------------------------------------------------


func light() -> void:
	if _defer("light"):
		return
	face_foe()
	if _counter_t > 0.0:
		_counter_t = 0.0
		_chain.reset()
		var base := roundi(stat("counter_damage", 20.0))
		_start_move(
			CombatRules.enemy_damage(base, true), roundi(stat("counter_stagger", 50.0)),
			stat("light_time", 0.32), "counter", true, 2)
		did("counter")
		return
	if is_guarding():
		if not hero.vitals.spend(stat("bash_cost", 15.0)):
			return
		_chain.reset()
		_start_move(roundi(stat("bash_damage", 5.0)), roundi(stat("bash_stagger", 30.0)), stat("bash_time", 0.35), "bash", false, 1)
		did("bash")
		return
	match opening():
		"sprint":
			_chain.opened_with("dash", _clock)
			_finisher("dash")
			did("charge")
			return
		"dodge":
			_chain.opened_with("riposte", _clock)
			_light("riposte")
			did("riposte")
			return
		"air":
			_chain.opened_with("air", _clock)
			_light("air")
			return
	var hit := _chain.press(_clock)
	if int(hit.step) < ComboBook.MAX:
		_light(str(hit.move))
	elif bool(hit.paused):  # the held-back finisher: slower, and it staggers harder
		_start_move(roundi(stat("sweep_damage", 15.0)), roundi(stat("sweep_stagger", 20.0)) * 2,
				stat("sweep_time", 0.45) * 1.25, str(hit.move), false, 2)
		did("held_slam")
	else:
		_finisher(str(hit.move))
		did("chain")


func _light(move: String) -> void:
	_start_move(roundi(stat("light_damage", 10.0)), roundi(stat("light_stagger", 8.0)), stat("light_time", 0.32), move)


func _finisher(move: String) -> void:
	_start_move(roundi(stat("sweep_damage", 15.0)), roundi(stat("sweep_stagger", 20.0)), stat("sweep_time", 0.45), move, false, 1)


## The move last started (a MOVES key).
func last_move() -> String:
	return _last_move


func heavy() -> void:
	if is_guarding():
		return
	if _defer("heavy"):
		return
	if not hero.vitals.spend(stat("heavy_cost", 20.0)):
		return
	_chain.reset()
	face_foe()
	_heavies += 1
	_start_move(roundi(stat("heavy_damage", 25.0)), roundi(stat("heavy_stagger", 35.0)), stat("heavy_time", 0.7),
			"heavy" if _heavies % 2 == 1 else "heavy_spin", true, 2)
	did("heavy")


## How far the ground breaker and the payback reach.
const MOVE_REACH := 3.0
const QUAKE_PART := 0.5


## The skill "Ground breaker": half the heavy's damage to everyone near whom the stick itself misses
## (those straight ahead and close get the stick).
func _quake(blow: HitInfo) -> void:
	var at := hero.global_position + Vector3.UP * 0.8
	for e in foes_near(at, MOVE_REACH):
		var d := e.global_position - hero.global_position
		d.y = 0.0
		if d.length() < 1.9 and _forward().angle_to(d) < 0.9:
			continue
		side_hit(e, at, roundi(blow.damage * QUAKE_PART), 25, 4.0)
	_ripple(26)


func _ripple(count: int) -> void:
	var lv := hero.get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.dust(hero.global_position + Vector3.UP * 0.1, count, 2.6)
		lv.shake(Feedback.HURT_SHAKE * 0.5)
	Audio.sfx("slam", 1.3)


## `is_heavy` tags the hit for puzzles (heavy and counter hits break cracked walls).
func _start_move(dmg: int, stagger: int, time: float, pose: String, is_heavy := false, weight := 0) -> void:
	_busy_t = time
	_last_move = pose
	var info := HitInfo.new()
	info.damage = out_damage(dmg)
	info.stagger = stagger
	info.knock = _forward() * KNOCK
	info.from_pos = hero.global_position
	info.team = "hero"
	info.source = "melee"
	info.heavy = is_heavy
	info.weight = weight
	var move: Array = MOVES.get(pose, MOVES["slice"])
	info.sound = "clang" if pose == "bash" else ("clack" if str(move[2]) == "stick" else "")
	_fire_info = info
	_fire_in = time * HIT_START
	_fire_len = time * HIT_LENGTH
	_play_pose(pose, time)
	hero.step_in(_forward(), float(move[1]), time * 0.75)
	var colour := TRAIL_BIG if weight > 0 else TRAIL
	match str(move[2]):
		"stick":
			var stick: Variant = hero.props.get("stick")
			if stick is Node3D and is_instance_valid(stick):
				swing_trail(stick, Vector3(0.0, 0.25, 0.0), stick, Vector3(0.0, 1.12, 0.0), time * 0.5, colour, time * 0.18)
		"foot":
			kick_trail(time * 0.5, colour, time * 0.18)
	if hero.figure != null:
		hero.figure.kick(Vector3.FORWARD, 0.10 + 0.07 * weight)
	if pose == "kick" or pose == "dash":
		Audio.sfx("effort_dash" if pose == "dash" else "kick")
	elif weight > 0:
		Audio.sfx("swing_heavy", 1.1 - 0.12 * weight)
	else:
		Audio.sfx("swing")


# --- guard / block / counter ----------------------------------------------------------------


## `fresh_press` is false when the hero re-asserts a still-held guard after a forced release;
## only a real new press restarts the timed-block window.
func guard(on: bool, fresh_press := true) -> void:
	_want_guard = on
	if on and fresh_press:
		_guard_age = 0.0
	# The block pose is HeroAnim's "block" while is_guarding().


func on_hit(info: HitInfo) -> String:
	if info == null or hero == null:
		return "none"
	var from_dir := info.from_pos - hero.global_position
	var res := CombatRules.resolve_block(is_guarding(), _guard_age, _forward(), from_dir, info.unblockable)
	if res == "timed":
		did("block")
		_counter_t = stat("counter_window", CombatRules.COUNTER_WINDOW)
		if has_move("payback"):
			var at := hero.global_position + Vector3.UP * 0.8
			for e in foes_near(at, MOVE_REACH):
				side_hit(e, at, out_damage(8), 40, 9.0)
			_ripple(18)
		return "timed"
	if res == "block":
		if hero.vitals.spend(stat("block_cost", CombatRules.BLOCK_STAMINA)):
			did("block")
			return "block"
		# Not enough stamina: the guard breaks and the hit lands.
		_break_t = stat("guard_break_time", 0.6)
		_guard_age = NO_GUARD_AGE
		_cancel_action()
		return "none"
	# The hit lands: any swing in progress is interrupted.
	_cancel_action()
	return "none"


func dodge() -> bool:
	if not super.dodge():
		return false
	_cancel_action()
	return true


# --- lid throw ------------------------------------------------------------------------------


func skill() -> void:
	if is_instance_valid(_lid) or hero == null or busy():
		return
	var level := hero.get_parent()
	if level == null:
		return
	var start := HeroKit.clear_spawn(hero, hero.global_position + LID_HAND, _forward() * 0.5)
	var dir := forward_assist(start, stat("lid_range", 10.0))
	var t: Node3D = hero.lock_target
	if t != null and is_instance_valid(t):
		var aim_at: Vector3 = t.call("lock_point") if t.has_method("lock_point") else t.global_position
		var d := aim_at - start
		if d.length() > 0.1:
			dir = d.normalized()
	var lid := Lid.new()
	lid.hero = hero
	lid.dir = dir
	lid.speed = stat("lid_speed", 18.0)
	lid.max_range = stat("lid_range", 10.0)
	lid.out_time = stat("lid_return_time", 0.9)
	lid.info = HitInfo.new()
	lid.info.damage = out_damage(roundi(stat("lid_damage", 12.0)))
	lid.info.stagger = roundi(stat("lid_stagger", 10.0))
	lid.info.team = "hero"
	lid.info.source = "lid"
	lid.info.sound = "clang"
	lid.add_child(_make_lid_mesh())
	lid.returned.connect(_on_lid_returned)
	level.add_child(lid)
	lid.global_position = start
	lid.reset_physics_interpolation()
	_lid = lid
	Audio.sfx("lid_throw")
	did("lid")
	if _lid_held != null and is_instance_valid(_lid_held):
		_lid_held.visible = false
	_busy_t = 0.25
	hero.figure.play_move("throw", 0.25, 0.3)


func _on_lid_returned() -> void:
	_lid = null
	if _lid_held != null and is_instance_valid(_lid_held):
		_lid_held.visible = true
	if _want_guard:
		_guard_age = NO_GUARD_AGE
	if hero != null and is_instance_valid(hero):
		hero.emit_signal("lid_returned")


## Kinematic flying lid. Out along `dir` at `speed` for `max_range` m or `out_time` s, then
## home to the hero's hand; hits each Hurtbox owner at most once (switches included, through
## their Hurtbox). Both legs raycast the world each step: a wall on the way out starts the
## return at once, and a wall on the way back ends the flight (the lid is caught).
class Lid extends Node3D:
	signal returned

	const RADIUS := 0.4
	const CATCH_DIST := 0.5
	const MASK_WORLD := 1

	var hero: Hero = null
	var dir := Vector3.FORWARD
	var speed := 18.0
	var max_range := 10.0
	var out_time := 0.9
	var info: HitInfo = null

	var _returning := false
	var _travelled := 0.0
	var _elapsed := 0.0
	var _hit: Dictionary = {}
	var _shape := SphereShape3D.new()

	func _init() -> void:
		_shape.radius = RADIUS
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

	func _physics_process(delta: float) -> void:
		if hero == null or not is_instance_valid(hero) or hero.state == Hero.State.DEAD:
			# No hand to fly back to: just free (the kit restores its held lid via `returned`).
			returned.emit()
			queue_free()
			return
		var hand := hero.global_position + Vector3(0.0, 0.8, 0.0)
		var from := global_position
		if not _returning:
			var to := from + dir * speed * delta
			var wall := _wall_hit(from, to)
			if not wall.is_empty():
				# Zero normal: the lid started inside the wall, so it turns back where it is.
				if (wall.normal as Vector3) == Vector3.ZERO:
					to = from
				else:
					to = (wall.position as Vector3) - dir * 0.05
				_returning = true
			global_position = to
			_travelled += speed * delta
			_elapsed += delta
			if _travelled >= max_range or _elapsed >= out_time:
				_returning = true
		else:
			var to_hand := hand - from
			var step := speed * delta
			if to_hand.length() <= maxf(step, CATCH_DIST):
				_catch()
				return
			var to := from + to_hand.normalized() * step
			if not _wall_hit(from, to).is_empty():
				_catch()
				return
			global_position = to
		rotate_y(delta * 20.0)
		_check_hits()

	func _wall_hit(from: Vector3, to: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD)
		q.collide_with_areas = false
		q.hit_from_inside = true
		return get_world_3d().direct_space_state.intersect_ray(q)

	func _catch() -> void:
		Audio.sfx("lid_catch")
		returned.emit()
		queue_free()

	func _check_hits() -> void:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _shape
		q.transform = Transform3D(Basis.IDENTITY, global_position)
		q.collision_mask = Hurtbox.LAYER_ENEMY_HIT
		q.collide_with_areas = true
		q.collide_with_bodies = false
		for r in get_world_3d().direct_space_state.intersect_shape(q, 16):
			var hb := r.get("collider") as Hurtbox
			if hb == null or hb.owner_node == null or _hit.has(hb.owner_node):
				continue
			_hit[hb.owner_node] = true
			if hb.owner_node.has_method("take_hit"):
				var i := info.duplicate_info()
				i.from_pos = global_position
				i.knock = dir * TotoyKit.KNOCK
				var who := hb.owner_node
				who.take_hit(i)
				Feedback.hero_hit(who, i, global_position)


# --- animation ------------------------------------------------------------------------------


## Plays the figure clip for `pose` (MOVES) with its contact inside the hit window.
func _play_pose(pose: String, time: float) -> void:
	if hero == null or hero.figure == null:
		return
	hero.figure.play_move(str(MOVES.get(pose, MOVES["slice"])[0]), time)
