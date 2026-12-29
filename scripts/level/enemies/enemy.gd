class_name Enemy
extends CharacterBody3D
## Base enemy, data-driven from data/enemies.json (forest imp, root husk, elite husk). State
## machine from EnemyBrain; melee enemies chase through a NavigationAgent3D on the level's "Nav"
## region and fall back to a straight line when there is no path yet. Facing is locked during
## windup, which makes the lunge dodgeable. The swing is a box `swing_radius` deep, as wide as
## `swing_arc`, in front. `combo` > 1 rewinds straight into a second, shorter windup (also
## flashed). Bat and Wisp (Task 9) extend this and override the brain, movement and look.
## The body is a code-built EnemyLook (one per family, EnemyLook.for_kind) inside the Figure's
## body: idle each physics step, the wind-up tell (lean back and rise), a hit squash and the
## death sink.

signal windup_started
signal died

const GRAVITY := 24.0
const LAYER_ENEMY := 4
const MASK_WORLD := 1
const MASK_HERO := 2
const LUNGE_SPEED := 10.0
const KNOCK_DECAY := 12.0
const HEAD_HEIGHT := 0.7
const FIGURE_HEIGHT := 0.8
## The hp bar's height over the figure (m).
const BAR_GAP := 0.3
const FLASH_TIME := 0.08
const DEATH_TIME := 0.6
## Closer than this, chase straight at the target instead of following the path.
const NAV_DIRECT := 2.0
## Re-path when the target has moved this far since the last request.
const NAV_REPATH := 0.5

## Story difficulty: every wind-up lasts this much longer.
const STORY_WINDUP := 1.25

var kind: String = "forest_imp"
var hp: int = 1
## Full hp (the HUD's boss bar and lock bar read it).
var max_hp: int = 1
var poise: int = 1
## Full poise: poise returns to it each time it breaks (the HUD's stagger line reads both).
var max_poise: int = 1
## Size multiplier from the definition's `scale` (body, figure and hurtbox).
var size_mult := 1.0
## The hero; set by Level.
var target: Node3D = null
## An `elite: true` enemy marker: an "Elite" label, and Level shows the boss bar in range.
var elite := false

var _def: Dictionary = {}
var _def_fast: Dictionary = {}
var _state := "idle"
var _state_time := 0.0
## Where it first stood, and how far under that counts as having gone over an edge.
const FALL := 7.0
var _post := Vector3.INF
var _facing := 0.0
var _knock_vel := Vector3.ZERO
var _alive := true
var _ready_done := false
var _combo_left := 0
var _fast_windup := false
var _slow_mult := 1.0
var _slow_t := 0.0
var _reveal_t := 0.0

var _figure: Figure
var _elook: EnemyLook = null
var _hurtbox: Hurtbox
var _hitbox: Hitbox
var _shape: CollisionShape3D
var _label: Label3D
var _state_label: Label3D
var _agent: NavigationAgent3D = null
var _nav_goal := Vector3.INF
var _meshes: Array = []
var _orig_mats: Dictionary = {}
var _flashing := false


func setup(p_kind: String) -> void:
	kind = p_kind
	_def = Db.enemy(kind).duplicate()  # never change the Db cache
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_def["windup"] = float(_def.get("windup", 0.6)) * STORY_WINDUP  # a longer tell
	hp = int(_def.get("hp", 1))
	max_hp = maxi(1, hp)
	poise = int(_def.get("poise", 1))
	max_poise = maxi(1, poise)
	size_mult = maxf(0.1, float(_def.get("scale", 1.0)))
	_def_fast = _def.duplicate()
	# The combo's second windup is half-length, but long enough that its hit lands after the
	# hero's post-hit invulnerability ends (otherwise the second swing could never hurt).
	_def_fast["windup"] = maxf(float(_def.get("windup", 0.6)) * 0.5,
			Hero.INVULN_TIME - EnemyBrain.ATTACK_TIME + 0.15)
	if _ready_done:
		_build_figure()


## This enemy's wind-up in seconds (story difficulty already applied).
func windup_time() -> float:
	return float(_def.get("windup", 0.6))


func lock_point() -> Vector3:
	return global_position + Vector3(0, HEAD_HEIGHT * size_mult, 0)


## Just over its head: the HUD's hp bar sits here.
func bar_point() -> Vector3:
	return global_position + Vector3(0, _figure_height() + BAR_GAP, 0)


## From where a boss's marker stands to the middle of its arena (marker `middle`: [col, row]). A boss
## can wait by its throne, but everything it does is measured from the middle.
static func to_middle(m: Dictionary, cell := 2.0) -> Vector3:
	var mid: Variant = m.get("middle", null)
	var at: Variant = m.get("at", null)
	if not mid is Array or not at is Array:
		return Vector3.ZERO
	return Vector3(float(mid[0]) - float(at[0]), 0.0, float(mid[1]) - float(at[1])) * cell


func is_alive() -> bool:
	return _alive


func state() -> String:
	return _state


## Current speed multiplier (resin slows it below 1).
func speed_mult() -> float:
	return _slow_mult if _slow_t > 0.0 else 1.0


## Marks it as the level's elite: an "Elite" label over it (Level shows its boss bar in range).
func mark_elite() -> void:
	if elite:
		return
	elite = true
	var l := Label3D.new()
	l.name = "EliteLabel"
	l.text = "Elite"
	l.modulate = Color("#e0a526")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 44
	l.outline_size = 10
	l.pixel_size = 0.01
	l.position = Vector3(0, 2.0 * size_mult, 0)
	l.outline_modulate = UiKit.INK
	if UiKit.font() != null:
		l.font = UiKit.font()
	add_child(l)


## Starts chasing now, seen or not (a nest spawn, a scripted moment, tests).
func alert() -> void:
	if _alive and _state == "idle":
		_enter(_alert_state())


## Puts the brain in `s` now (tests and scripted moments).
func force_state(s: String) -> void:
	if _alive:
		_enter(s)


## Kills it with the death animation (a beaten nest takes its spawns with it).
func die() -> void:
	if _alive:
		_die()


## Resin: speed times `mult` for `seconds`. Over a running slow, the longer remaining time and
## the stronger (smaller) multiplier both win.
func apply_slow(mult: float, seconds: float) -> void:
	if seconds <= 0.0:
		return
	var m := clampf(mult, 0.0, 1.0)
	if _slow_t > 0.0:
		_slow_mult = minf(_slow_mult, m)
		_slow_t = maxf(_slow_t, seconds)
	else:
		_slow_mult = m
		_slow_t = seconds


## Teks's reveal: shows the state label for `seconds`.
func reveal(seconds: float) -> void:
	_reveal_t = maxf(_reveal_t, seconds)


func is_revealed() -> bool:
	return _reveal_t > 0.0


## Kind -> [its voice, pitch]. The wind-up plays it as is, a hurt higher and a death lower.
const VOICES := {
	"forest_imp": ["voice_imp", 1.0], "root_husk": ["voice_husk", 1.0], "root_husk_elite": ["voice_husk", 0.7],
	"shadow_bat": ["voice_bat", 1.0], "lantern_wisp": ["voice_wisp", 1.0], "burrow_mite": ["voice_mite", 1.0],
	"crystal_beetle": ["voice_beetle", 1.0], "decoy_spirit": ["voice_wisp", 0.75], "tunnel_brute": ["voice_brute", 1.0],
	"tin_soldier": ["voice_soldier", 1.0], "aswang": ["shriek", 1.0], "duwende_king": ["voice_brute", 1.2],
}


## VOICES and the packs' own.
static func voices() -> Dictionary:
	return WorldPacks.dict("voices", VOICES)


## Lets out this kind's voice at `pitch` times its own.
func voice(pitch := 1.0, db := 0.0) -> void:
	var v: Array = voices().get(kind, ["voice_husk", 1.2])
	Audio.sfx_at(str(v[0]), global_position, float(v[1]) * pitch, db)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	if _def.is_empty():
		setup(kind)
	add_to_group("enemies")
	collision_layer = LAYER_ENEMY
	collision_mask = MASK_WORLD | MASK_HERO
	_facing = rotation.y

	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25 * size_mult
	cap.height = 0.8 * size_mult
	_shape.shape = cap
	_shape.position = Vector3(0, 0.4 * size_mult, 0)
	add_child(_shape)

	_figure = Figure.new()
	_figure.name = "Figure"
	_figure.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_figure)

	_hurtbox = Hurtbox.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.set_team("enemy")
	_hurtbox.owner_node = self
	var hs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.25 * size_mult
	hcap.height = 0.8 * size_mult
	hs.shape = hcap
	hs.position = Vector3(0, 0.4 * size_mult, 0)
	_hurtbox.add_child(hs)
	add_child(_hurtbox)

	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	_hitbox.set_team("enemy")
	_build_hitbox()
	add_child(_hitbox)

	_label = Label3D.new()
	_label.name = "Alert"
	_label.text = "!"
	_label.modulate = Color(0.9, 0.1, 0.1)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 96
	_label.pixel_size = 0.01
	_label.position = Vector3(0, 0.65 + 1.3 * size_mult, 0)  # clear of the hp bar
	_label.visible = false
	if UiKit.font() != null:
		_label.font = UiKit.font()
	_label.outline_modulate = UiKit.INK
	_label.outline_size = 24
	add_child(_label)

	_state_label = Label3D.new()
	_state_label.name = "StateLabel"
	_state_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_state_label.no_depth_test = true
	_state_label.font_size = 48
	_state_label.pixel_size = 0.01
	_state_label.modulate = Color("#d9c8ff")
	_state_label.position = Vector3(0, 0.65 + 1.7 * size_mult, 0)
	_state_label.visible = false
	if UiKit.font() != null:
		_state_label.font = UiKit.font()
	add_child(_state_label)

	if _uses_nav():
		_agent = NavigationAgent3D.new()
		_agent.name = "Agent"
		_agent.radius = 0.4
		_agent.height = 1.2
		_agent.path_desired_distance = 0.5
		_agent.target_desired_distance = 0.5
		add_child(_agent)

	_build_figure()
	add_to_group("lockable")
	_ready_done = true


## Melee swing: a box `swing_radius` deep, as wide as the `swing_arc` chord, from just in front
## of the body outward.
func _build_hitbox() -> void:
	var r := float(_def.get("swing_radius", 1.0))
	var arc := clampf(float(_def.get("swing_arc", 90.0)), 10.0, 360.0)
	var width := 2.0 * r if arc >= 180.0 else 2.0 * r * sin(deg_to_rad(arc) * 0.5)
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(width, 1.0), 0.8 * size_mult, r)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.5 * size_mult, -(0.25 * size_mult + r * 0.5))


## Overridden by kinds that fly or float (no navmesh).
func _uses_nav() -> bool:
	return true


## The figure's height in metres (the look is built in Figure.BASE_HEIGHT units inside it).
func _figure_height() -> float:
	return FIGURE_HEIGHT * size_mult


## This enemy's look; Bat, Wisp and Aswang get theirs from their brain through for_kind.
func _make_look() -> EnemyLook:
	return EnemyLook.for_kind(kind, _def)


## The code-built body (null before _ready).
func look() -> EnemyLook:
	return _elook


func _build_figure() -> void:
	var body := _figure.setup_empty(_figure_height())
	_elook = _make_look()
	_elook.name = "Look"
	body.add_child(_elook)
	_elook.build(_def, Figure.BASE_HEIGHT)
	_collect_meshes()


## Remembers the figure's meshes (all of the look's, nested in pivots) and their materials for
## the white flash.
func _collect_meshes() -> void:
	_meshes.clear()
	_orig_mats.clear()
	var body := _figure.body()
	if body == null:
		return
	for c in body.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(c)
		_orig_mats[c] = (c as MeshInstance3D).material_override
	_flashing = false


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	if _dozes():
		_nap += 1
		if _nap % DOZE_TICKS != 0:
			return
		if _elook != null:
			_elook.idle(delta * (DOZE_TICKS - 1))
	if _elook != null:
		_elook.idle(delta)
	_state_time += delta
	if _post == Vector3.INF:
		_post = global_position
	elif global_position.y < _post.y - FALL:
		_fell()
		return
	_slow_t = maxf(0.0, _slow_t - delta)
	_reveal_t = maxf(0.0, _reveal_t - delta)
	var dist := 999.0
	if target != null and is_instance_valid(target):
		dist = _flat_dist(target.global_position)
	var seen := _needs_sight() and _can_see()
	var next := _decide(dist, seen)
	if next == "windup" and _state != "attack" and not _my_turn():
		next = _state
	if next != _state:
		_enter(next)
	_move(delta)
	_update_flash()
	_update_state_label()


## Idle, at rest and far beyond noticing the hero, a creature lives one tick in DOZE_TICKS: most of
## a level's are, all the time, and a phone feels every one of them.
const DOZE_TICKS := 4
const DOZE_FAR := 28.0
## Further than it could notice the hero from, by this much, whatever its aggro.
const DOZE_MARGIN := 10.0
## Not all on the same tick.
var _nap := int(get_instance_id() >> 3) % DOZE_TICKS


func _dozes() -> bool:
	if _state != "idle" or _state_time < 1.0 or target == null or not is_instance_valid(target) \
			or velocity.length_squared() > 0.01 or _knock_vel.length_squared() > 0.01 or _slow_t > 0.0 or _reveal_t > 0.0:
		return false
	return _flat_dist(target.global_position) > maxf(DOZE_FAR, float(_def.get("aggro", 10.0)) + DOZE_MARGIN)


## Over an edge (a rush, or a good shove): that is the end of an ordinary one. A guardian or a boss
## climbs back to its post, worse for the trip, so it can always still be beaten.
func _fell() -> void:
	velocity = Vector3.ZERO
	_knock_vel = Vector3.ZERO
	global_position = _post
	reset_physics_interpolation()
	if not _must_stay():
		_die()
		return
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.dust(_post, 14, 1.8)
	hp = maxi(1, hp - maxi(1, roundi(max_hp * 0.1)))
	_enter("stagger" if _can_stagger() else _alert_state())


## Ordinary enemies take turns: two may be attacking at once, but they never start together, so a
## dodge is always in time. A guardian lets an attack that has begun finish
## (not for long), and the others hold back while it strikes. Bosses wait for nobody.
const TURN_GAP := 0.6
const TURN_REACH := 16.0
## How long a guardian lets the others go first.
const GUARDIAN_PATIENCE := 2.5
## The physics frame its last wind-up began on.
var _began := -1000


func _my_turn() -> bool:
	if not is_inside_tree() or str(_def.get("brain", "")).begins_with("boss"):
		return true
	if elite and _state_time > GUARDIAN_PATIENCE:
		return true
	var busy := 0
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or e == self or not e.is_alive():
			continue
		if _flat_dist(e.global_position) > TURN_REACH:
			continue
		if elite:
			if not e._must_stay() and (e._state == "windup" or e._state == "attack" or e._state == "dive"):
				return false  # it lets a smaller one finish first
			continue
		if e._must_stay():
			if e.elite and (e._state == "windup" or e._state == "attack"):
				return false  # all eyes on the guardian while it strikes
			continue
		if Engine.get_physics_frames() - e._began < int(TURN_GAP * Engine.physics_ticks_per_second):
			return false
		busy += 1 if e._state == "windup" else 0
	return busy < 2


## Whether a level may depend on beating this one face to face.
func _must_stay() -> bool:
	return elite or str(_def.get("brain", "")).begins_with("boss")


## The brain's next state. Bat and Wisp override this with their own brains.
func _decide(dist: float, seen: bool) -> String:
	var def := _def_fast if _fast_windup else _def
	return EnemyBrain.decide(_state, dist, _state_time, def, seen, _combo_left)


## Whether this frame needs a line-of-sight ray (only idle, for the melee brain).
func _needs_sight() -> bool:
	return _state == "idle"


## The state alert() jumps to.
func _alert_state() -> String:
	return "chase"


func _flat_dist(p: Vector3) -> float:
	var d := p - global_position
	d.y = 0.0
	return d.length()


func _can_see() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if _flat_dist(target.global_position) > float(_def.get("aggro", 10.0)):
		return false
	var from := global_position + Vector3(0, HEAD_HEIGHT * size_mult, 0)
	var to := target.global_position + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _face_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	_face_dir(target.global_position - global_position)


func _face_dir(d: Vector3) -> void:
	d.y = 0.0
	if d.length() < 0.01:
		return
	_facing = atan2(-d.x, -d.z)
	rotation.y = _facing


func _forward() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func _enter(next: String) -> void:
	var prev := _state
	_state = next
	_state_time = 0.0
	if prev == "windup":
		_set_telegraph(false)
	if prev == "attack" and _hitbox != null and _hitbox.is_active():
		_hitbox.cancel()
	match next:
		"windup":
			_began = Engine.get_physics_frames()
			if prev == "attack" and _combo_left > 0:
				_combo_left -= 1
				_fast_windup = true
			else:
				_combo_left = maxi(0, int(_def.get("combo", 1)) - 1)
				_fast_windup = false
			_face_target()  # locked from here until the lunge ends
			_set_telegraph(true)
			windup_started.emit()
			voice()
		"attack":
			var info := HitInfo.new()
			info.damage_q = int(_def.get("damage_q", 1))
			info.damage = 0
			info.stagger = 0
			info.knock = _forward() * 4.0
			info.from_pos = global_position
			info.team = "enemy"
			info.attacker = self
			_hitbox.fire(info, EnemyBrain.ATTACK_TIME)
			Audio.sfx_at("enemy_swing", global_position, 1.0 / maxf(size_mult, 0.5))
		"stagger":
			_combo_left = 0
			_fast_windup = false
			_hitbox.cancel()
			_set_telegraph(false)
		"dead":
			_hitbox.cancel()
			_set_telegraph(false)
		_:
			_fast_windup = false


func _move(delta: float) -> void:
	var v := velocity
	if not is_on_floor():
		v.y -= GRAVITY * delta
	else:
		v.y = 0.0
	var horiz := Vector3.ZERO
	match _state:
		"chase":
			_face_dir(_chase_dir())
			horiz = _forward() * float(_def.get("speed", 3.5)) * speed_mult()
		"attack":
			horiz = _forward() * float(_def.get("lunge_speed", LUNGE_SPEED)) * speed_mult()
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	if _state != "attack":
		horiz += _knock_vel
	v.x = horiz.x
	v.z = horiz.z
	velocity = v
	move_and_slide()


## Direction to walk: along the navmesh path, or straight at the target when the path is empty,
## the map has not synced yet, or the target is within NAV_DIRECT.
func _chase_dir() -> Vector3:
	if target == null or not is_instance_valid(target):
		return _forward()
	var straight := target.global_position - global_position
	straight.y = 0.0
	if _agent == null or straight.length() <= NAV_DIRECT or not is_inside_tree():
		return straight
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return straight
	if _nav_goal == Vector3.INF or _nav_goal.distance_to(target.global_position) > NAV_REPATH:
		_nav_goal = target.global_position
		_agent.target_position = _nav_goal
	var nxt := _agent.get_next_path_position()
	if _agent.get_current_navigation_path().is_empty():
		return straight
	var d := nxt - global_position
	d.y = 0.0
	return d if d.length() > 0.05 else straight


func take_hit(info: HitInfo) -> void:
	if not _alive:
		return
	hp -= info.damage
	HUD3D.damage_number(self, lock_point(), info.damage, info.heavy)
	if hp > 0 and randf() < 0.6:  # not every blow gets a cry
		voice(1.3, -5.0)
	poise -= info.stagger
	if info.slow > 0.0:
		apply_slow(info.slow, info.slow_time)
	var k := info.knock
	k.y = 0.0
	_knock_vel = k
	if hp <= 0:
		_die()
		return
	if _elook != null:
		_elook.hit()
		_elook.recoil(basis.inverse() * _knock_dir(info), info.weight)
	if info.element == "gust":
		_gust_hit(info)
	if poise <= 0:
		poise = int(_def.get("poise", 1))
		if _state != "stagger" and _can_stagger():
			_enter("stagger")


## Which way a hit throws it: along the knock, else away from the hit.
func _knock_dir(info: HitInfo) -> Vector3:
	var d := info.knock if info.knock.length() > 0.1 else global_position - info.from_pos
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -_forward()


## Whether a poise break may stagger it now (the Aswang is immune while dousing or summoning).
func _can_stagger() -> bool:
	return true


## Teks's gust: the knock above already pushes it back with no damage. Bat staggers.
func _gust_hit(_info: HitInfo) -> void:
	pass


func _die() -> void:
	_alive = false
	Audio.sfx_at("enemy_die", global_position)
	voice(0.7)
	var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if lv != null:
		lv.dust(global_position + Vector3.UP * 0.3 * size_mult, 12, 1.6 * size_mult)
	_enter("dead")
	remove_from_group("lockable")
	remove_from_group("enemies")
	_hurtbox.set_deferred("monitorable", false)
	_hurtbox.set_deferred("collision_layer", 0)
	_hitbox.set_deferred("monitoring", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	velocity = Vector3.ZERO
	_restore_materials()
	_state_label.visible = false
	if _elook != null:
		_elook.die(DEATH_TIME)
	var tw := create_tween()
	tw.tween_interval(DEATH_TIME)
	tw.tween_callback(_finish_death)


func _finish_death() -> void:
	died.emit()
	queue_free()


# --- telegraph -------------------------------------------------------------

func _set_telegraph(on: bool) -> void:
	_label.visible = on
	if _elook != null:
		_elook.tell(on)  # lean back and rise
	if not on:
		_restore_materials()


func _update_state_label() -> void:
	var on := _reveal_t > 0.0
	_state_label.visible = on
	if on:
		_state_label.text = _state


## Two white flashes of FLASH_TIME each, at the start of every windup.
func _update_flash() -> void:
	var t := _state_time
	var want := _state == "windup" and (t < FLASH_TIME or (t >= 2.0 * FLASH_TIME and t < 3.0 * FLASH_TIME))
	if want == _flashing:
		return
	_flashing = want
	if want:
		var white := Toon.material(Color.WHITE, true, Color.WHITE)
		for m in _meshes:
			(m as MeshInstance3D).material_override = white
	else:
		_restore_materials()


func _restore_materials() -> void:
	_flashing = false
	for m in _meshes:
		if is_instance_valid(m):
			(m as MeshInstance3D).material_override = _orig_mats.get(m)
