class_name SpiritNest
extends StaticBody3D
## Spirit nest mini-boss: a twisted cone of roots (NestLook, DOME_RADIUS * 2 across) round a
## pulsing heart, with three glowing eyes.
## It wakes when the hero comes within WAKE_RANGE. Before each wave it pulses for PULSE_TIME
## (the emission ramps up and a ring grows: the tell), then spawns the wave on the ring at
## SPAWN_RADIUS through Level.spawn_enemy. Cleared, it opens for `open_time` s and only then
## takes damage; while closed, hits just "clink". Lockable (weak point exposed while open) and a
## puzzle source, active once dead. Death sinks the dome, takes its living spawns with it and
## emits active_changed(true). NestRules holds the phases.

signal active_changed(on: bool)

const COLOR := Color("#4a2f5a")
const EYE := Color("#ff6ad5")
const DOME_RADIUS := 1.25
const WAKE_RANGE := 8.0
const PULSE_TIME := 1.0
const SPAWN_RADIUS := 3.0
const CLINK_TIME := 0.12
const SINK_TIME := 1.2
const LAYERS := 1 | 64
const RAMP_STEPS := 5

var marker_id := ""
## For the HUD lock bar ("kind" names no enemies.json entry; max_hp is read instead).
var kind := "spirit_nest"
var body_color := COLOR
var hp := 150
var max_hp := 150
var rules: NestRules = null
## Living enemies of the current wave.
var spawned: Array[Enemy] = []

var _dead := false
var _pulse_t := -1.0
var _clink_t := 0.0
## The heart (NestLook.heart): its material carries the pulse tell.
var _dome: MeshInstance3D = null
var _look: NestLook = null
var _ring: MeshInstance3D = null
var _eyes: Array[MeshInstance3D] = []
var _hurtbox: Hurtbox = null
var _shown_step := -1


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	max_hp = maxi(1, int(m.get("hp", 150)))
	hp = max_hp
	var w: Variant = m.get("waves", [])
	rules = NestRules.new(w if w is Array else [], float(m.get("open_time", 6.0)))
	collision_layer = LAYERS
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = DOME_RADIUS
	cs.shape = sph
	add_child(cs)
	_look = _make_look()
	_look.name = "Look"
	add_child(_look)
	_look.build({"color": body_color.to_html(false), "brain": "nest"}, DOME_RADIUS * 1.6)
	_dome = _look.heart()
	_eyes = _look.eyes()
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	_ring.mesh = tm
	_ring.material_override = Toon.material(EYE, false, EYE)
	_ring.position = Vector3(0, 0.08, 0)
	_ring.visible = false
	add_child(_ring)
	_hurtbox = LevelBuilder.make_hurtbox(self, Vector3(DOME_RADIUS * 2.0 + 0.6, 1.8, DOME_RADIUS * 2.0 + 0.6), Vector3(0, 0.9, 0))
	add_child(_hurtbox)
	add_to_group("lockable")


func _make_look() -> NestLook:
	return NestLook.new()


## The code-built body (EnemyLook contract: body() holds every mesh).
func look() -> NestLook:
	return _look


func lock_point() -> Vector3:
	return global_position + Vector3(0, 0.9, 0)


## Over the dome: the HUD's hp bar sits here while it is locked and asleep.
func bar_point() -> Vector3:
	return global_position + Vector3(0, DOME_RADIUS * 1.6 + 0.4, 0)


func is_alive() -> bool:
	return not _dead


func is_weak_exposed() -> bool:
	return rules != null and rules.phase == "open"


## Puzzle source: active once beaten.
func is_active() -> bool:
	return _dead


func _physics_process(delta: float) -> void:
	if _dead or rules == null:
		return
	if _look != null:
		_look.idle(delta)
	_clink_t = maxf(0.0, _clink_t - delta)
	_prune()
	if not rules.started:
		var hero := Hero.current(get_tree())
		if hero != null and hero.global_position.distance_to(global_position) <= WAKE_RANGE:
			rules.start()
	match rules.phase:
		"spawning":
			if _pulse_t < 0.0:
				_pulse_t = 0.0
				Audio.sfx_at("voice_brute", global_position, 0.6)  # the pulse is its tell
			_pulse_t += delta
			if _pulse_t >= PULSE_TIME:
				_pulse_t = -1.0
				_spawn_wave()
				rules.on_spawned()
		"closed":
			if rules.started and spawned.is_empty():
				rules.on_wave_cleared()
		"open":
			rules.tick(delta)
	_update_look()


func _prune() -> void:
	var alive: Array[Enemy] = []
	for e in spawned:
		if is_instance_valid(e) and e.is_alive():
			alive.append(e)
	spawned = alive


func _spawn_wave() -> void:
	var lv := get_tree().get_first_node_in_group("level")
	if lv == null or not lv.has_method("spawn_enemy"):
		return
	var kinds := rules.spawn_list()
	var n := maxi(1, kinds.size())
	for i in kinds.size():
		var a := TAU * float(i) / float(n)
		var pos := global_position + Vector3(cos(a) * SPAWN_RADIUS, 0.05, sin(a) * SPAWN_RADIUS)
		var e: Enemy = lv.call("spawn_enemy", str(kinds[i]), pos)
		if e != null:
			e.alert()
			spawned.append(e)


func take_hit(info: HitInfo) -> void:
	if _dead or info == null:
		return
	if not rules.can_take_damage():
		_clink_t = CLINK_TIME
		return
	hp = maxi(0, hp - info.damage)
	HUD3D.damage_number(self, lock_point(), info.damage, info.heavy)
	Audio.sfx_at("enemy_hit", global_position)
	rules.on_damage(hp)
	if rules.phase == "dead":
		_die()


func _die() -> void:
	_dead = true
	Audio.sfx_at("enemy_die", global_position, 0.8)
	remove_from_group("lockable")
	set_deferred("collision_layer", 0)
	if _hurtbox != null:
		_hurtbox.set_deferred("collision_layer", 0)
		_hurtbox.set_deferred("monitorable", false)
	for e in spawned:
		if is_instance_valid(e):
			e.die()
	spawned.clear()
	_ring.visible = false
	var tw := create_tween()
	tw.tween_property(_look, "position:y", -DOME_RADIUS * 1.6, SINK_TIME)
	active_changed.emit(true)


## Emission ramps up through the pulse (in RAMP_STEPS steps so materials stay cached), the ring
## grows to SPAWN_RADIUS, the eyes burn bright while open, and a clink flashes white.
func _update_look() -> void:
	var step := 0
	if _clink_t > 0.0:
		step = -2
	elif rules.phase == "open":
		step = -1
	elif _pulse_t >= 0.0:
		step = 1 + mini(RAMP_STEPS - 1, int(_pulse_t / PULSE_TIME * RAMP_STEPS))
	_ring.visible = _pulse_t >= 0.0
	if _ring.visible:
		var r := lerpf(0.3, SPAWN_RADIUS, clampf(_pulse_t / PULSE_TIME, 0.0, 1.0))
		_ring.scale = Vector3(r, 1.0, r)
	if step == _shown_step:
		return
	_shown_step = step
	match step:
		-2:
			_dome.material_override = Toon.material(Color.WHITE, true, Color.WHITE)
		-1:
			_dome.material_override = Toon.material(body_color, true, body_color * 0.6)
		0:
			_dome.material_override = Toon.material(body_color.lightened(0.2), true, EYE * 0.15)
		_:
			_dome.material_override = Toon.material(body_color, true, EYE * (float(step) / RAMP_STEPS))
	var eye_glow := EYE if step == -1 else EYE * 0.4
	for eye in _eyes:
		eye.material_override = Toon.material(EYE, false, eye_glow)
