class_name WhiteLady
extends Enemy
## The White Lady, World 5's boss (kind `multo`, brain "boss_multo", decisions in LadyBrain). She is
## grieving, not cruel. Only she shines in the wet ground; her false selves don't. Each hero has an
## edge (Totoy's timed block turns the sleeve, Nene can ring the bells from afar, Teks's reveal clears
## the false selves), and anyone can win without it.

const ARENA_RADIUS := 11.0
## The part of the island that never sinks, and how far she goes from its middle.
const KEEP := 7.0
const BELL_RING := 5.2
const SPEED := 3.4
const COME_SPEED := 6.5
const HOLD_DIST := 5.0
const HEIGHT := 2.3

var phase := 1
var handled_phase := 1
var home := Vector3.ZERO
var arena_radius := ARENA_RADIUS
var doubles: Array[LadyDouble] = []
var bells: Array[BellAnchor] = []
var last_wave: LakeWave = null

var _tell_mult := 1.0
var _boss_shown := false
var _attacks := 0
var _ward_at := -99
var _again := false
var _wave_dir := Vector3.FORWARD
var _circle := 1.0
var _hero_down := false
var _mirror: MeshInstance3D = null
var _veil: MeshInstance3D = null


func configure(m: Dictionary) -> void:
	arena_radius = maxf(7.0, float(m.get("radius", ARENA_RADIUS)))


func _ready() -> void:
	super._ready()
	add_to_group("white_lady")
	home = global_position
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP
	# Her reflection: drawn at every graphics level, because it is how to tell her apart.
	_mirror = EchoBellPost._glow_mesh(GroundMark.disc(), Color.WHITE)
	_mirror.name = "Reflection"
	_mirror.material_override = Flood._flat(Color("#eaf4ff"), 0.5)
	_mirror.scale = Vector3(1.15, 1.0, 1.15)
	_mirror.position.y = 0.09
	_mirror.visible = true
	add_child(_mirror)
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 2.8
	sm.radial_segments = 20
	sm.rings = 10
	_veil = EchoBellPost._glow_mesh(sm, Color.WHITE)
	_veil.name = "Ward"
	_veil.material_override = Flood._flat(Color("#c9b0ff"), 0.22)
	_veil.position.y = 1.2
	add_child(_veil)


func _figure_height() -> float:
	return HEIGHT


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


func _alert_state() -> String:
	return "drift"


## Only a turned sleeve or the last bell stops her.
func _can_stagger() -> bool:
	return false


func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 1.6, 2.8)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.8, -1.5)


func warded() -> bool:
	return bells.any(func(b: BellAnchor) -> bool: return is_instance_valid(b) and not b.is_rung())


func _ward_due() -> bool:
	return handled_phase >= 2 and not warded() and _attacks - _ward_at >= LadyBrain.WARD_REST


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	var hit := info.duplicate_info()
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * LadyBrain.damage_mult(_state, warded())))
	hit.knock = Vector3.ZERO
	if warded():
		Audio.sfx_at("block", global_position, 1.4, -4.0)
	super.take_hit(hit)
	if _alive and _state == "idle":
		_enter("drift")


func on_timed_block() -> void:
	if _alive and _state == "sweep":
		_enter("stagger")


## Teks's reveal and the Echo Bell: the false selves go.
func reveal(seconds: float) -> void:
	super.reveal(seconds)
	_dispel()


func on_echo() -> void:
	_dispel()


## A bell of hers was struck; the last one breaks the ward.
func bell_rung() -> void:
	if _alive and not warded():
		_ward_at = _attacks
		_enter("stagger")


func _decide(dist: float, _seen: bool) -> String:
	phase = LadyBrain.phase_for(hp, max_hp)
	return LadyBrain.decide(phase, _state, _state_time, dist, handled_phase, LadyBrain.attack_at(phase, _attacks), _ward_due(), _again, _tell_mult)


func _enter(next: String) -> void:
	var prev := _state
	super._enter(next)
	if prev == "sweep":
		_hitbox.cancel()
	var tell := next.begins_with("wind_")
	_label.visible = tell
	if tell:
		windup_started.emit()
	match next:
		"drift":
			_show_boss_bar()
			_circle = -_circle
			_again = false
			_pose("drift")
		"come":
			_pose("drift")
			voice(1.1, -3.0)
		"wind_sweep":
			_face_target()
			_pose("reach")
			voice()
		"sweep":
			_pose("sweep")
			Audio.sfx_at("swing_heavy", global_position, 1.1)
			_hitbox.fire(_blow(), LadyBrain.SWEEP_TIME)
		"wind_wave":
			_again = prev == "wave"
			_pose("raise")
			voice(0.85)
			_call_wave()
		"wave":
			_pose("drift")
		"summon":
			handled_phase = maxi(handled_phase, 2)
			_pose("raise")
			voice(0.7, 3.0)
			_ring_ward()
		"sink":
			handled_phase = 3
			_pose("raise")
			voice(0.6, 4.0)
			_sink()
		"recover", "stagger":
			_pose("low")
	if next == "stagger":
		_clear_waves()
	# A sweep or a wave is over: on to the next one in the list.
	if (next == "recover" or next == "stagger") and prev != "stagger" and prev != "recover":
		_attacks += 1


func _pose(p: String) -> void:
	var lk := _elook as LadyLook
	if lk != null:
		lk.pose(p)
	for d in doubles:
		if is_instance_valid(d) and d.is_alive():
			d.copy_pose(p)


func _blow() -> HitInfo:
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 4))
	info.damage = 0
	info.knock = _forward() * 7.0
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	return info


## A wave from one of the four sides of the lake, the second one square to the first. One gap is
## near the hero, the other across from it.
func _call_wave() -> void:
	if get_parent() == null:
		return
	_wave_dir = _wave_dir.cross(Vector3.UP) if _again else [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][randi() % 4]
	var at := target.global_position - home if target != null and is_instance_valid(target) else Vector3.ZERO
	var x := at.dot(_wave_dir.cross(Vector3.UP).normalized())
	var near := clampf(x + (4.2 if x < 0.0 else -4.2), -6.0, 6.0)
	var gaps: Array[float] = [near, near + (7.6 if near < 0.0 else -7.6)]
	last_wave = LakeWave.rise(get_parent(), home, _wave_dir, arena_radius, LadyBrain.WAVE_TELL * _tell_mult, gaps, int(_def.get("damage_q", 4)) - 1, self)


func _clear_waves() -> void:
	if is_inside_tree():
		for w in get_tree().get_nodes_in_group("lake_wave"):
			w.queue_free()


func _ring_ward() -> void:
	_dispel()
	_drop_bells()
	if get_parent() == null:
		return
	_ward_at = _attacks
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI * 0.5
		var b := BellAnchor.new()
		b.lady = self
		get_parent().add_child(b)
		b.global_position = home + Vector3(cos(a), 0.0, sin(a)) * BELL_RING
		b.rotation.y = -a + PI * 0.5
		bells.append(b)
	var n := LadyBrain.doubles_for(maxi(phase, 2))
	for i in n:
		var d := LadyDouble.new()
		get_parent().add_child(d)
		d.setup(self, TAU * float(i + 1) / float(n + 1), _def, HEIGHT)
		d.global_position = global_position
		doubles.append(d)


func _dispel() -> void:
	for d in doubles:
		if is_instance_valid(d):
			d.dispel()
	doubles.clear()


func _drop_bells() -> void:
	for b in bells:
		if is_instance_valid(b):
			b.queue_free()
	bells.clear()


func _sink() -> void:
	Audio.sfx_at("rumble", global_position, 0.8, 5.0)
	var lv := _level()
	if lv != null:
		lv.shake(Feedback.DIVE_SHAKE)
	if is_inside_tree():
		for s in get_tree().get_nodes_in_group("sink_stone"):
			(s as SinkStone).warn()


## Everything she changed goes back: when she is at rest, and when the hero starts over.
func put_in_order() -> void:
	_dispel()
	_drop_bells()
	_clear_waves()
	if is_inside_tree():
		for s in get_tree().get_nodes_in_group("sink_stone"):
			(s as SinkStone).restore()


func _level() -> Level:
	return get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null


func _show_boss_bar() -> void:
	var lv := _level()
	if not _boss_shown and lv != null and lv.hud != null:
		lv.hud.show_boss(str(_def.get("name", "White Lady")), self)
		_boss_shown = true


func _physics_process(delta: float) -> void:
	var hero := target as Hero
	if _alive and hero != null and is_instance_valid(hero):
		if hero.state == Hero.State.DEAD:
			_hero_down = true
		elif _hero_down:  # back from the checkpoint: the phases open again one by one
			_hero_down = false
			put_in_order()
			handled_phase = 1
			global_position = home
			_enter("drift")
	super._physics_process(delta)
	if _veil != null:
		_veil.visible = _alive and warded()


func _move(delta: float) -> void:
	var flat := Vector3.ZERO
	var to := (target.global_position if target != null and is_instance_valid(target) else home) - global_position
	to.y = 0.0
	var way := to.normalized() if to.length() > 0.1 else _forward()
	match _state:
		"drift", "wave":
			_face_dir(way)
			flat = (way.cross(Vector3.UP) * _circle + way * clampf((to.length() - HOLD_DIST) * 0.6, -1.0, 1.0)).normalized() * SPEED
		"come":
			_face_dir(way)
			flat = way * COME_SPEED if to.length() > 2.0 else Vector3.ZERO
		"wind_sweep":
			if _state_time < 0.4:
				_face_dir(way)
		"recover":
			# She comes down within reach.
			flat = way * SPEED * 0.8 if to.length() > 2.4 and _state_time < 0.9 else Vector3.ZERO
	flat *= speed_mult()
	_knock_vel = Vector3.ZERO
	var next := global_position + flat * delta - home
	next.y = 0.0
	if next.length() > KEEP:
		flat = -next.normalized() * 2.0
		_circle = -_circle
	velocity = Vector3(flat.x, 0.0 if is_on_floor() else velocity.y - GRAVITY * delta, flat.z)
	move_and_slide()


func _die() -> void:
	put_in_order()
	_mirror.visible = false
	Audio.sfx_at("lullaby", global_position, 1.0, 4.0)
	super._die()
