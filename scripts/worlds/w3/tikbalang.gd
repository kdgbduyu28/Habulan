class_name Tikbalang
extends Enemy
## The Tikbalang, World 3's boss (brain "boss_tikbalang", decisions in TikbalangBrain). He charges
## down lanes among false shapes of himself; only he has a shadow and raises dust. Each hero has an
## edge (Nene's pebble breaks a tell, Totoy's timed block turns the kick, Teks's reveal clears the
## false shapes) and everyone can lead a charge into a standing stone.

const ARENA_RADIUS := 13.0
## He never leaves this part of the arena: the rim breaks away.
const KEEP := 10.4
const CHARGE_SPEED := 14.0
## Between two lanes there is room to stand: his and a false shape's blows reach 1.3 m.
const LANE_GAP := 3.9
const PROWL_DIST := 6.0
const HEIGHT := 2.7

var phase := 1
var handled_phase := 1
## The middle of the arena, and how far that is from where he waits.
var home := Vector3.ZERO
var _off := Vector3.ZERO
var arena_radius := ARENA_RADIUS
var doubles: Array[Silhouette] = []

var _tell_mult := 1.0
var _boss_shown := false
var _lane_from := Vector3.ZERO
var _lane_dir := Vector3.FORWARD
var _lane_len := 0.0
var _ended := false
var _stone := false
var _again := false
var _circle := 1.0
var _shadow: MeshInstance3D = null
var _dust_t := 0.0


func configure(m: Dictionary) -> void:
	arena_radius = maxf(6.0, float(m.get("radius", ARENA_RADIUS)))
	_off = to_middle(m)
	home += _off


func _ready() -> void:
	super._ready()
	home = global_position
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP
	# His own dark shadow, drawn even when real shadows are switched off: the way to tell him apart.
	_shadow = MeshInstance3D.new()
	_shadow.name = "FloorShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.25
	disc.height = 0.02
	disc.radial_segments = 24
	_shadow.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.02, 0.02, 0.06, 0.62)
	_shadow.material_override = mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position.y = 0.06
	add_child(_shadow)


func _figure_height() -> float:
	return HEIGHT


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


func _alert_state() -> String:
	return "prowl"


func _can_stagger() -> bool:
	return _state == "prowl" or _state == "recover"


func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 1.8, 1.7)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.9, -0.3)


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null or _state == "fade":
		return
	var stop := TikbalangBrain.interrupts(_state, info.source)
	var hit := info.duplicate_info()
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * TikbalangBrain.damage_mult(_state)))
	hit.knock = Vector3.ZERO
	super.take_hit(hit)
	if not _alive:
		return
	if stop:
		_enter("flinch")
	elif _state == "idle":
		_enter("prowl")


## A Totoy timed block turns the kick back on him.
func on_timed_block() -> void:
	if _alive and _state == "kick":
		_enter("stagger")


## Teks's reveal undoes every false shape at once.
func reveal(seconds: float) -> void:
	super.reveal(seconds)
	_dispel()


func _decide(dist: float, _seen: bool) -> String:
	phase = TikbalangBrain.phase_for(hp, max_hp)
	return TikbalangBrain.decide(phase, _state, _state_time, dist, handled_phase, _ended, _stone, _again, _tell_mult)


func _enter(next: String) -> void:
	super._enter(next)
	var tell := ["wind_charge", "wind_kick", "turn"].has(next)
	_label.visible = tell
	if tell:
		windup_started.emit()
	_figure.visible = next != "fade"
	_shadow.visible = next != "fade"
	match next:
		"prowl":
			_show_boss_bar()
			_circle = -_circle
			_pose("walk")
		"fade":
			_puff()
			Audio.sfx_at("poof", global_position, 0.7, 2.0)
			_again = false
		"wind_charge":
			_line_up()
			_pose("paw")
			Audio.sfx_at("neigh", global_position, 1.0, 4.0)
		"turn":
			_again = true
			_line_up_again()
			_pose("paw")
			Audio.sfx_at("neigh", global_position, 1.25, 3.0)
		"charge":
			_ended = false
			_stone = false
			_pose("run")
			_hitbox.fire(_blow(8.0), TikbalangBrain.CHARGE_MAX)
			for d in doubles:
				if is_instance_valid(d):
					d.charge()
		"wind_kick":
			_face_target()
			_face_dir(-_forward())  # hooves first
			_pose("rear")
			voice(0.9)
		"kick":
			_pose("kick")
			Audio.sfx_at("swing_heavy", global_position, 0.8)
			var k := _blow(10.0)
			k.knock = -_forward() * 10.0
			_hitbox.position.z = 1.4  # behind him
			_hitbox.fire(k, TikbalangBrain.KICK_TIME)
		"howl":
			handled_phase = phase
			_pose("rear")
			_howl()
		"stagger", "flinch":
			_dispel()
			_pose("down")
		"recover":
			_pose("spent")
	if next != "kick":
		_hitbox.position.z = -0.3


func _pose(p: String) -> void:
	var lk := _elook as TikbalangLook
	if lk != null:
		lk.pose(p)


func _blow(knock: float) -> HitInfo:
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 4))
	info.damage = 0
	info.knock = _forward() * knock
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	return info


func _aim() -> Vector3:
	var at := target.global_position if target != null and is_instance_valid(target) else home
	return Vector3(at.x, home.y, at.z)


## Steps out of the mist on the rim, lined up with the hero, with false shapes in lanes beside him.
func _line_up() -> void:
	var a := randf() * TAU
	var start := home + Vector3(cos(a), 0.0, sin(a)) * KEEP
	if start.distance_to(_aim()) < 6.0:
		start = home - (start - home)
	global_position = start
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_set_lane(start)
	_puff()
	_dispel()
	var side := _lane_dir.cross(Vector3.UP).normalized()
	var offs := TikbalangBrain.lanes(TikbalangBrain.doubles_for(phase), LANE_GAP)
	for i in range(1, offs.size()):
		var s := Silhouette.new()
		get_parent().add_child(s)
		s.setup(_def, HEIGHT)
		s.speed = CHARGE_SPEED
		s.place(start + side * offs[i], _lane_dir, _lane_len)
		doubles.append(s)


func _line_up_again() -> void:
	_set_lane(global_position)


func _set_lane(from: Vector3) -> void:
	_lane_from = from
	var d := _aim() - from
	d.y = 0.0
	_lane_dir = d.normalized() if d.length() > 0.2 else (home - from).normalized()
	_face_dir(_lane_dir)
	# On through the hero to the far rim: where the lane leaves the circle he keeps to.
	var o := from - home
	o.y = 0.0
	var b := o.dot(_lane_dir)
	_lane_len = maxf(3.0, -b + sqrt(maxf(0.0, b * b - o.length_squared() + KEEP * KEEP)))


func _dispel() -> void:
	for d in doubles:
		if is_instance_valid(d):
			d.dispel()
	doubles.clear()


## Phase 2 wakes the wind and drops the rim; phase 3 turns the wind round.
func _howl() -> void:
	Audio.sfx_at("neigh", global_position, 0.7, 6.0)
	Audio.sfx_at("boss_roar", global_position, 1.2)
	_shake()
	if not is_inside_tree():
		return
	for w in get_tree().get_nodes_in_group("wind"):
		if w is WindZone:
			(w as WindZone).reverse()
	for c in get_tree().get_nodes_in_group("crumble"):
		if c is CrumbleSlab and (c as CrumbleSlab).boss:
			(c as CrumbleSlab).fall()


func _shake() -> void:
	var lv := _level()
	if lv != null:
		lv.shake(Feedback.DIVE_SHAKE)


func _puff() -> void:
	var lv := _level()
	if lv != null:
		lv.dust(global_position + Vector3.UP, 14, 1.8)


func _level() -> Level:
	return get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null


func _show_boss_bar() -> void:
	if _boss_shown:
		return
	var lv := _level()
	if lv != null and lv.hud != null:
		lv.hud.show_boss(str(_def.get("name", "Tikbalang")), self)
		_boss_shown = true


func _move(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	var flat := Vector3.ZERO
	match _state:
		"prowl":
			var to := _aim() - global_position
			to.y = 0.0
			_face_dir(to)
			var way := to.normalized() if to.length() > 0.1 else _forward()
			flat = (way.cross(Vector3.UP) * _circle + way * clampf((to.length() - PROWL_DIST) * 0.5, -1.0, 1.0)).normalized() \
					* float(_def.get("speed", 4.2)) * speed_mult()
		"wind_charge", "turn":
			if _state_time < 0.5 and _state == "turn":
				_line_up_again()
			_hoof_dust(delta, 0.16)
		"charge":
			flat = _lane_dir * CHARGE_SPEED
			_hoof_dust(delta, 0.07)
			_ended = (global_position - _lane_from).dot(_lane_dir) >= _lane_len
	_knock_vel = Vector3.ZERO
	if _state == "prowl":  # he keeps off the rim
		var next := global_position + flat * delta - home
		next.y = 0.0
		if next.length() > KEEP:
			flat = -next.normalized() * 2.0
			_circle = -_circle
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()
	if _state == "charge":
		for i in get_slide_collision_count():
			var s := get_slide_collision(i).get_collider() as StandingStone
			if s != null and not _stone:
				_stone = true
				_hitbox.cancel()
				s.struck()
				_shake()
				_puff()


func _hoof_dust(delta: float, every: float) -> void:
	_dust_t -= delta
	if _dust_t > 0.0:
		return
	_dust_t = every
	Audio.sfx_at("hoof", global_position, randf_range(0.9, 1.1), 2.0)
	var lv := _level()
	if lv != null:
		lv.dust(global_position + Vector3.UP * 0.1, 5, 0.9)


func _die() -> void:
	_dispel()
	if is_inside_tree():
		for w in get_tree().get_nodes_in_group("wind"):
			if w is WindZone:
				(w as WindZone).dormant = true
		for c in get_tree().get_nodes_in_group("crumble"):
			if c is CrumbleSlab and (c as CrumbleSlab).boss:
				(c as CrumbleSlab).restore()
	Audio.sfx_at("neigh", global_position, 0.6, 5.0)
	super._die()
