class_name Hari
extends Enemy
## Hari ng Kadiliman, the last boss (brain "boss_hari", decisions in HariBrain). Each hero has an
## edge: a Totoy timed block on the cleave or the dash staggers him, Nene's shot spoils the blades
## while they hang, Teks's spark spoils the spikes and a reveal thins the veil. In phase 2 the
## three seal points open him to anyone. Whatever he does to the arena is undone when he falls,
## and when the hero does.

const ARENA_RADIUS := 13.0
const HEIGHT := 2.9
const DASH_SPEED := 21.0
const DASH_LENGTH := 10.5
const BLADE_SPEED := 10.5
const GUARDS := 2
const LANE := Color("#ff4ad0")

var phase := 1
var handled_phase := 1
## The middle of the arena, and how far that is from where he waits.
var home := Vector3.ZERO
var _off := Vector3.ZERO
var arena_radius := ARENA_RADIUS
var guards: Array[Enemy] = []
## Seal points still holding the veil.
var points_left := 0
## Set once the three have been broken: the veil never comes back.
var unveiled := false

var _attacks := 0
var _chain := 0
var _first := true
var _tell_mult := 1.0
var _boss_shown := false
var _lane: MeshInstance3D = null
var _lane_dir := Vector3.FORWARD
var _blades_left := 0
var _blade_t := 0.0
var _rise_left := 0
var _rise_t := 0.0
var _veil: MeshInstance3D = null
var _calmed := false


func configure(m: Dictionary) -> void:
	arena_radius = maxf(6.0, float(m.get("radius", ARENA_RADIUS)))
	_off = to_middle(m)
	home += _off


func _ready() -> void:
	super._ready()
	home = global_position
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP
	_lane = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.03, 1.0)
	_lane.mesh = bm
	_lane.material_override = _glass(Color(LANE, 0.45))
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.top_level = true
	_lane.visible = false
	add_child(_lane)
	_veil = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.7
	sm.height = 3.8
	sm.radial_segments = 24
	sm.rings = 12
	_veil.mesh = sm
	_veil.material_override = _glass(Color("#8a3ad0", 0.3))
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.position.y = HEIGHT * 0.5
	_veil.visible = false
	add_child(_veil)


static func _glass(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m


func _figure_height() -> float:
	return HEIGHT


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


func _alert_state() -> String:
	return "stalk"


func _can_stagger() -> bool:
	return _state == "stalk" or _state == "recover"


func is_veiled() -> bool:
	return points_left > 0 and not is_revealed()


func living_guards() -> int:
	var n := 0
	for g in guards:
		if is_instance_valid(g) and g.is_alive():
			n += 1
	return n


func next_attack() -> String:
	return HariBrain.attack_at(phase, _attacks, living_guards())


## The hero stands outside the court: nothing touches him, and he goes back to the middle to wait.
func hero_outside() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var out := target.global_position - home
	out.y = 0.0
	return out.length() > arena_radius + 1.0


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	if hero_outside():  # no sniping from the corridor
		Audio.sfx_at("shield", global_position, 0.7)
		return
	var stop := HariBrain.interrupts(_state, info.source, info.element)
	var veiled := is_veiled()
	var hit := info.duplicate_info()
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * HariBrain.damage_mult(_state, veiled)))
	hit.knock = Vector3.ZERO
	if veiled:
		hit.stagger = 0
		Audio.sfx_at("shield", global_position, 0.7)
	# He can't be beaten before the veil has been up and come down.
	if not unveiled:
		hit.damage = mini(hit.damage, maxi(0, hp - ceili(float(max_hp) * (HariBrain.PHASE3 + 0.01))))
	super.take_hit(hit)
	if not _alive:
		return
	if stop:
		_enter("flinch")
	elif _state == "idle":
		_enter("stalk")


## A Totoy timed block turns the sword, or the whole king.
func on_timed_block() -> void:
	if _alive and (_state == "cleave" or _state == "dash"):
		_enter("stagger")


func _decide(dist: float, _seen: bool) -> String:
	if _calmed:
		return "idle"
	phase = HariBrain.phase_for(hp, max_hp)
	return HariBrain.decide(phase, _state, _state_time, dist, handled_phase, next_attack(), _chain, _first, points_left, _tell_mult)


func _enter(next: String) -> void:
	var prev := _state
	super._enter(next)
	if prev == "cleave" or prev == "dash":
		_hitbox.cancel()
	var tell := next.begins_with("wind_")
	_label.visible = tell
	_lane.visible = next == "wind_dash"
	if tell:
		var a := next.trim_prefix("wind_")
		_first = prev != a
		if _first:
			_chain = HariBrain.chain_for(a, phase)
		windup_started.emit()
		_face_target()
		voice(1.0 if _first else 1.2, 1.0)
	match next:
		"stalk":
			_show_boss_bar()
			_pose("walk")
		"wind_blades":
			_pose("blades")
		"blades":
			_blades_left = blade_count()
			_blade_t = 0.0
		"wind_cleave":
			_pose("cleave")
		"cleave":
			_chain -= 1
			_pose("swing")
			Audio.sfx_at("swing_heavy", global_position, 0.75, 2.0)
			_hitbox.fire(_blow(8.0), 0.3)
		"wind_rise":
			_pose("rise")
		"rise":
			_rise_left = 5
			_rise_t = 0.0
		"wind_dash":
			_pose("dash")
		"dash":
			_chain -= 1
			_pose("dash")
			Audio.sfx_at("arrow", global_position, 0.6, 5.0)
			_hitbox.fire(_blow(9.0), float(HariBrain.ACTS.dash))
		"summon":
			_pose("call")
			_call_guards()
		"corrupt":
			handled_phase = 2
			_pose("call")
			_corrupt()
		"flinch", "stagger":
			_chain = 0
			_pose("down")
		"fallen":
			_chain = 0
			_pose("down")
			Audio.sfx_at("boss_roar", global_position, 0.7, 3.0)
			_shake()
		"recover":
			_pose("spent")
	# Every finished attack moves the list on (a stopped one too).
	if ["recover", "flinch", "stagger"].has(next) and prev != "recover" or prev == "summon" and next == "stalk":
		_attacks += 1


func _pose(p: String) -> void:
	var lk := _elook as HariLook
	if lk != null:
		lk.pose(p)


func blade_count() -> int:
	return 2 + clampi(phase, 1, 3)


func _blow(knock: float) -> HitInfo:
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 5))
	info.damage = 0
	info.knock = _forward() * knock
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	return info


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _alive:
		return
	var hero := Hero.current(get_tree())  # not `target`: a fallen hero is no target
	if hero != null:
		if hero.state != Hero.State.DEAD:
			_calmed = false
		elif not _calmed:
			_calmed = true
			_calm()
	_veil.visible = is_veiled()
	if _veil.visible:
		_veil.scale = Vector3.ONE * (1.0 + 0.04 * sin(_state_time * 5.0))
	if _state == "blades" and _blades_left > 0:
		_blade_t -= delta
		if _blade_t <= 0.0:
			_blade_t = 0.13
			_throw_blade()
	elif _state == "rise" and _rise_left > 0:
		_rise_t -= delta
		if _rise_t <= 0.0:
			_rise_t = 0.34
			_rise_left -= 1
			_spike()
	if _state == "wind_dash":
		_show_lane()


func _throw_blade() -> void:
	var n := blade_count()
	var i := n - _blades_left
	_blades_left -= 1
	if target == null or not is_instance_valid(target) or get_parent() == null:
		return
	var from := global_position + Vector3.UP * 1.5 + _forward() * 0.7
	var to := target.global_position + Vector3.UP * 0.8 - from
	var way := to.normalized().rotated(Vector3.UP, deg_to_rad(15.0) * (float(i) - float(n - 1) * 0.5))
	var info := _blow(4.0)
	info.damage_q = 2
	info.source = "spell"
	info.from_pos = from
	var p := Projectile.new()
	p.name = "ShadowBlade"
	p.info = info
	p.dir = way
	p.team = "enemy"
	p.speed = BLADE_SPEED
	p.max_range = 20.0
	p.radius = 0.28
	p.add_to_group("shadow_blade")
	var pen := MeshPen.new()
	pen.tube([Vector3(0, 0, 0.5), Vector3(0, 0, 0.1), Vector3(0, 0, -0.75)], 0.17, 0.0, 4, Color("#7a2aa8"), 0.7, 1.0)
	pen.tube([Vector3(-0.32, 0, 0.36), Vector3(0.32, 0, 0.36)], 0.05, 0.05, 4, LANE, 1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 1.0))
	p.add_visual(mi)
	get_parent().add_child(p)
	p.global_position = from
	p.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	p.reset_physics_interpolation()
	Audio.sfx_at("arrow", from, 0.8)


## Spikes under the hero, again and again: keep walking and none of them land.
func _spike() -> void:
	if target == null or not is_instance_valid(target) or get_parent() == null:
		return
	var at := target.global_position
	at.y = home.y
	if (at - home).length() <= arena_radius + 1.0:
		DarkBurst.at(get_parent(), at, 1.7, 0.95 * _tell_mult, 2, self)


## The dash's lane on the floor: it follows the hero, then holds still for the last 0.28 s.
func _show_lane() -> void:
	if _state_time < HariBrain.tell_for("dash", phase, _first) * _tell_mult - 0.28:
		_face_target()
	_lane_dir = _forward()
	_lane.global_transform = Transform3D(Basis.looking_at(_lane_dir, Vector3.UP).scaled_local(Vector3(1, 1, DASH_LENGTH)),
			Vector3(global_position.x, home.y + 0.08, global_position.z) + _lane_dir * DASH_LENGTH * 0.5)


func _call_guards() -> void:
	Audio.sfx_at("boss_roar", global_position, 1.1)
	var lv := _level()
	if lv == null:
		return
	for i in GUARDS - living_guards():
		var a := PI * float(i) + 0.8
		var e: Enemy = lv.spawn_enemy("shadow_guard", home + Vector3(cos(a), 0.02, sin(a)) * arena_radius * 0.6)
		if e != null:
			e.alert()
			guards.append(e)


func _points() -> Array[SealPoint]:
	var out: Array[SealPoint] = []
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("seal_point"):
			if n is SealPoint:
				out.append(n)
	return out


## The boss-only patches of bad ground.
func _patches() -> Array[Corruption]:
	var out: Array[Corruption] = []
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("corruption"):
			if n is Corruption and (n as Corruption).boss:
				out.append(n)
	return out


## Phase 2: the floor goes bad and the three points light up.
func _corrupt() -> void:
	Audio.sfx_at("boss_roar", global_position, 0.65, 5.0)
	_shake()
	var lv := _level()
	if lv != null:
		lv._toast("Break the three seals to tear his veil!")
	for c in _patches():
		c.spread()
	points_left = 0
	for p in _points():
		if not p.broken.is_connected(_point_broken):
			p.broken.connect(_point_broken)
		p.wake()
		points_left += 1
	unveiled = points_left == 0


func _point_broken() -> void:
	points_left = maxi(0, points_left - 1)
	if points_left > 0 or not _alive:
		return
	unveiled = true
	_clean_floor()
	_enter("fallen")


func _clean_floor() -> void:
	for c in _patches():
		c.clear()
	for p in _points():
		p.sleep()


## The hero fell: guards, bad ground and seal points go, and he waits at his throne. An
## unfinished phase 2 opens again from the start.
func _calm() -> void:
	_dismiss()
	points_left = 0
	if not unveiled:
		handled_phase = 1
	_chain = 0
	_attacks = 0
	global_position = home - _off
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_enter("idle")
	_pose("walk")


## Takes everything he made off the arena.
func _dismiss() -> void:
	for g in guards:
		if is_instance_valid(g) and g.is_alive():
			g.die()
	guards.clear()
	_clean_floor()
	if is_inside_tree():
		for b in get_tree().get_nodes_in_group("dark_burst") + get_tree().get_nodes_in_group("shadow_blade"):
			b.queue_free()


func _shake() -> void:
	var lv := _level()
	if lv != null:
		lv.shake(Feedback.DIVE_SHAKE)


func _level() -> Level:
	return get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null


func _show_boss_bar() -> void:
	if _boss_shown:
		return
	var lv := _level()
	if lv != null and lv.hud != null:
		lv.hud.show_boss(str(_def.get("name", "Hari ng Kadiliman")), self)
		_boss_shown = true


func _move(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	var flat := Vector3.ZERO
	match _state:
		"stalk":
			var out := target.global_position - home if target != null and is_instance_valid(target) else Vector3.ZERO
			out.y = 0.0
			var back := home - global_position
			back.y = 0.0
			if hero_outside():  # the hero has left the court: he waits in the middle
				_face_dir(back if back.length() > 1.0 else out)
				if back.length() > 1.0:
					flat = _forward() * float(_def.get("speed", 3.4))
				velocity.x = flat.x
				velocity.z = flat.z
				move_and_slide()
				return
			_face_dir(_chase_dir())
			if target != null and is_instance_valid(target) and _flat_dist(target.global_position) > 2.2:
				flat = _forward() * float(_def.get("speed", 3.4)) * speed_mult() * (1.35 if phase == 3 else 1.0)
		"cleave":
			flat = _forward() * 6.0
		"dash":
			flat = _lane_dir * DASH_SPEED * clampf(1.4 - _state_time * 1.6, 0.0, 1.0)
	if (_state == "wind_cleave" or _state == "wind_blades") and _state_time < 0.4:
		_face_target()
	_knock_vel = Vector3.ZERO
	var next := global_position + flat * delta - home
	next.y = 0.0
	if next.length() > arena_radius - 1.0:
		flat = Vector3.ZERO if next.length() < arena_radius - 0.6 else -next.normalized() * 3.0
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


func _die() -> void:
	_dismiss()
	points_left = 0
	_lane.visible = false
	_veil.visible = false
	_pose("down")
	Audio.sfx_at("boss_roar", global_position, 0.5, 5.0)
	super._die()
