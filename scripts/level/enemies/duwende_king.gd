class_name DuwendeKing
extends Enemy
## The Duwende King, World 2's boss (brain "boss_king", decisions in KingBrain). His front
## shrugs off most of a blow; the crystal pack on his back takes triple while he is spent after
## an attack, stunned, or charging his pulse. A Totoy timed block on the hammer stuns him.
## Like the Aswang he drops nothing: the arena's rewards are held back until he falls.

const ARENA_RADIUS := 13.0
const SAFE_RADIUS := 7.5
const SOLDIERS := 2
const GEARS := 3
const GEAR_SPEED := 7.0
const GEAR_GAP := 3.4
const BLAST_Q := 6
const PACK_LIT := Color("#ffffff")
const PULSE_COLOR := Color("#b98cff")

var phase := 1
## The last phase whose entry (soldiers / shrinking floor) has played.
var handled_phase := 1
var home := Vector3.ZERO
var arena_radius := ARENA_RADIUS
var soldiers: Array[Enemy] = []
var safe: SafeCircle = null
var last_ring: ShockRing = null

var _attacks := 0
var _tell_mult := 1.0
var _boss_shown := false
var _pack_state := -1
var _pulse_ball: MeshInstance3D = null
var _pulse_label: Label3D = null


func configure(m: Dictionary) -> void:
	arena_radius = maxf(4.0, float(m.get("radius", ARENA_RADIUS)))


func _ready() -> void:
	super._ready()
	home = global_position
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP
	_pulse_ball = MeshInstance3D.new()
	_pulse_ball.name = "Pulse"
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	_pulse_ball.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(PULSE_COLOR, 0.28)
	_pulse_ball.material_override = mat
	_pulse_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse_ball.position.y = 1.0
	_pulse_ball.visible = false
	add_child(_pulse_ball)
	_pulse_label = Label3D.new()
	_pulse_label.name = "PulseLabel"
	if UiKit.font() != null:
		_pulse_label.font = UiKit.font()
	_pulse_label.text = "HIT THE PACK!"
	_pulse_label.modulate = PULSE_COLOR
	_pulse_label.outline_modulate = UiKit.INK
	_pulse_label.outline_size = 18
	_pulse_label.font_size = 64
	_pulse_label.pixel_size = 0.01
	_pulse_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pulse_label.no_depth_test = true
	_pulse_label.position.y = _figure_height() + 0.9
	_pulse_label.visible = false
	add_child(_pulse_label)


func living_soldiers() -> int:
	var n := 0
	for s in soldiers:
		if is_instance_valid(s) and s.is_alive():
			n += 1
	return n


func next_attack() -> String:
	return KingBrain.attack_at(phase, _attacks, living_soldiers())


func _needs_sight() -> bool:
	return false


func _alert_state() -> String:
	return "stalk"


func _can_stagger() -> bool:
	return not ["summon", "shrink", "blast"].has(_state)


func is_behind(from: Vector3) -> bool:
	var d := from - global_position
	d.y = 0.0
	return d.length() > 0.05 and _forward().dot(d.normalized()) < KingBrain.BACK_DOT


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	var d := info.from_pos - global_position
	d.y = 0.0
	var dir := d.normalized() if d.length() > 0.05 else _forward()
	var mult := KingBrain.damage_mult(_state, _forward(), dir)
	var stop := KingBrain.stops_pulse(_state, is_behind(info.from_pos), info.heavy, info.element)
	var hit := info.duplicate_info()
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * mult))
	hit.knock = Vector3.ZERO
	if mult < 1.0:
		hit.stagger = roundi(float(info.stagger) * 0.5)
		Audio.sfx_at("block", global_position, 0.8)
	super.take_hit(hit)
	if not _alive:
		return
	if stop and _state == "pulse":
		_enter("stagger")
	elif _state == "idle":
		_enter("stalk")


## A Totoy timed block on the hammer stuns him.
func on_timed_block() -> void:
	if _alive and _state == "sweep":
		_enter("stagger")


func _decide(dist: float, _seen: bool) -> String:
	phase = KingBrain.phase_for(hp, max_hp)
	return KingBrain.decide(phase, _state, _state_time, dist, handled_phase, next_attack(), _tell_mult)


func _enter(next: String) -> void:
	var prev := _state
	super._enter(next)
	if prev == "sweep":
		_hitbox.cancel()
	var tell := next.begins_with("wind_") or next == "pulse"
	_label.visible = tell
	if tell:
		windup_started.emit()
		Audio.sfx_at("voice_brute", global_position, 0.85, 3.0)
	_pulse_ball.visible = next == "pulse"
	_pulse_label.visible = next == "pulse"
	match next:
		"stalk":
			_show_boss_bar()
			_pose("rest")
		"wind_sweep":
			_face_target()
			_pose("side")
		"sweep":
			_pose("sweep", 0.16)
			Audio.sfx_at("swing_heavy", global_position, 0.7)
			_hitbox.fire(_blow(), KingBrain.SWEEP_TIME)
		"wind_slam":
			_face_target()
			_pose("over", 0.4)
		"slam":
			_pose("down", 0.12)
			_slam()
		"wind_gears":
			_face_target()
			_pose("charge")
		"gears":
			_pose("down", 0.12)
			_roll_gears()
		"summon":
			handled_phase = maxi(handled_phase, 2)
			_pose("charge")
			_call_soldiers()
		"shrink":
			handled_phase = 3
			_pose("charge")
			_close_floor()
		"pulse":
			_pose("charge")
			Audio.sfx_at("screech", global_position, 0.6, 2.0)
		"blast":
			_blast()
		"recover", "stagger":
			_pose("down")
	# Every finished attack moves the list on (a stunned one too).
	if ["recover", "stagger"].has(next) and prev != "stagger" or prev == "summon" and next == "stalk":
		_attacks += 1
	_light_pack()


func _pose(p: String, time := 0.25) -> void:
	var lk := _elook as KingLook
	if lk != null:
		lk.pose(p, time)


## The pack burns white while it is worth hitting.
func _light_pack() -> void:
	var on := 1 if KingBrain.pack_open(_state) else 0
	var lk := _elook as KingLook
	if lk == null or on == _pack_state:
		return
	_pack_state = on
	for c in lk.pack:
		var m := Toon.material(KingLook.CRYSTAL.lightened(0.4), false, PACK_LIT) if on == 1 \
				else Toon.material(KingLook.CRYSTAL, false, KingLook.CRYSTAL * 0.5)
		c.material_override = m
		_orig_mats[c] = m


func _blow() -> HitInfo:
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 4))
	info.damage = 0
	info.knock = _forward() * 8.0
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	return info


func _slam() -> void:
	Audio.sfx_at("slam", global_position, 0.8, 4.0)
	_shake()
	# The floor jumps and his tin soldiers go over: his rest is the hero's turn, not theirs.
	for s in soldiers:
		if is_instance_valid(s) and s.is_alive():
			s._enter("stagger")
	var parent := get_parent()
	if parent == null:
		return
	last_ring = ShockRing.new()
	last_ring.damage_q = int(_def.get("damage_q", 4)) - 1
	last_ring.reach = 6.0 + float(phase)
	last_ring.attacker = self
	parent.add_child(last_ring)
	last_ring.global_position = global_position + _forward() * 1.4


## Cogs in side-by-side lanes, one of them through where the hero stands.
func _roll_gears() -> void:
	var parent := get_parent()
	if parent == null or target == null or not is_instance_valid(target):
		return
	Audio.sfx_at("gate", global_position, 0.6)
	var to := target.global_position - home
	var side := _forward().cross(Vector3.UP).normalized()
	if _attacks % 2 == 1:
		side = -side
	var across := side.cross(Vector3.UP)
	for i in GEARS:
		var off := across.dot(to) + float(i - 1) * GEAR_GAP
		if absf(off) >= arena_radius - 1.0:
			continue
		var half := sqrt(arena_radius * arena_radius - off * off)
		var lane := home + across * off
		parent.add_child(GearRoller.roll_out(lane - side * half, lane + side * half, GEAR_SPEED))


func _call_soldiers() -> void:
	Audio.sfx_at("boss_roar", global_position, 1.2)
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level == null or not level.has_method("spawn_enemy"):
		return
	for i in SOLDIERS - living_soldiers():
		var a := PI * float(i) + 0.6
		var e: Enemy = level.call("spawn_enemy", "tin_soldier", home + Vector3(cos(a), 0.0, sin(a)) * arena_radius * 0.6)
		if e != null:
			e.alert()
			soldiers.append(e)


func _close_floor() -> void:
	Audio.sfx_at("boss_roar", global_position, 0.7)
	if safe != null or get_parent() == null:
		return
	safe = SafeCircle.new()
	safe.setup(arena_radius + 1.0, minf(SAFE_RADIUS, arena_radius))
	get_parent().add_child(safe)
	safe.global_position = home


func _blast() -> void:
	Audio.sfx_at("boss_roar", global_position, 1.5)
	_shake()
	var hero := target as Hero
	if hero == null or not is_instance_valid(hero) or _flat_dist(hero.global_position) > arena_radius + 1.0 \
			or (hero.global_position - home).length() > arena_radius + 1.0:
		return
	var info := _blow()
	info.damage_q = BLAST_Q
	info.unblockable = true
	info.knock = (hero.global_position - global_position).normalized() * 8.0
	hero.take_hit(info)


func _shake() -> void:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if level != null:
		level.shake(Feedback.DIVE_SHAKE)


func _show_boss_bar() -> void:
	if _boss_shown or not is_inside_tree():
		return
	var level := get_tree().get_first_node_in_group("level")
	var hud: Variant = level.get("hud") if level != null else null
	if hud is HUD3D:
		(hud as HUD3D).show_boss(str(_def.get("name", "Duwende King")), self)
		_boss_shown = true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _alive and _state == "pulse":
		var k := clampf(_state_time / (KingBrain.PULSE_TIME * _tell_mult), 0.0, 1.0)
		_pulse_ball.scale = Vector3.ONE * lerpf(0.6, 3.2, k)
		_pulse_label.visible = fmod(_state_time, 0.5) < 0.35


func _move(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	var flat := Vector3.ZERO
	match _state:
		"stalk":
			_face_dir(_chase_dir())
			if target != null and is_instance_valid(target) and _flat_dist(target.global_position) > 1.8:
				flat = _forward() * float(_def.get("speed", 2.9)) * speed_mult() * (1.0 + 0.12 * float(phase - 1))
		"sweep":
			flat = _forward() * 5.0
	if _state.begins_with("wind_") and _state_time < 0.4:
		_face_target()
	_knock_vel = Vector3.ZERO
	# He keeps to his own arena, and to the lit circle once it has closed.
	var keep := (safe.radius if safe != null else arena_radius) - 0.8
	var next := global_position + flat * delta - home
	next.y = 0.0
	if next.length() > keep:
		flat = Vector3.ZERO if next.length() < keep + 0.3 else -next.normalized() * 3.0
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


func _die() -> void:
	for s in soldiers:
		if is_instance_valid(s):
			s.die()
	soldiers.clear()
	for g in get_tree().get_nodes_in_group("roller") if is_inside_tree() else []:
		if g is GearRoller and (g as GearRoller).once:
			g.queue_free()
	if safe != null:
		safe.queue_free()
		safe = null
	Audio.sfx_at("boss_roar", global_position, 0.6)
	super._die()
