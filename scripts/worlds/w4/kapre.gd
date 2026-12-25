class_name Kapre
extends Enemy
## The Kapre, World 4's boss (brain "boss_kapre", decisions in KapreBrain). Everyone can win by
## dodging the stomps, keeping to the clear lane in the smoke and breaking the knots; each hero has
## an edge (Totoy turns the branch and the sweep, Nene's pebble breaks a knot or his draw on the
## roll, Teks's reveal blows the smoke off). Beaten, he is himself again, and stays.

const HEIGHT := 4.4
const KEEP := 9.0
const KNOTS := 3
const KNOT_RING := 7.0
const SWEEP_REACH := 5.4
const SWEEP_ARC := 105.0
const RING_REACH := 11.0

var phase := 1
var handled_phase := 1
## The middle of the arena, and how far that is from where he waits.
var home := Vector3.ZERO
var _off := Vector3.ZERO
var arena_radius := 11.0
var knots: Array[RootKnot] = []
var smoke: ArenaSmoke = null

var _tell_mult := 1.0
var _boss_shown := false
var _n := 0
var _next := "stomp"
var _again := false
var _side := 1.0
var _swept := false
var _rest := Vector2i(-1, -1)
var _fan: MeshInstance3D = null
var _pulse: Label3D = null
var _pulse_t := 0.0
var _hinted: Dictionary = {}
var _loose: Array = []


func configure(m: Dictionary) -> void:
	arena_radius = maxf(6.0, float(m.get("radius", 11.0)))
	_off = to_middle(m)
	home += _off
	var r: Variant = m.get("rest", null)
	if r is Array and (r as Array).size() == 2:
		_rest = Vector2i(int(r[0]), int(r[1]))


func _ready() -> void:
	super._ready()
	home = global_position
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_tell_mult = STORY_WINDUP
	_fan = MeshInstance3D.new()
	_fan.mesh = _fan_mesh()
	_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fan.position.y = 0.08
	_fan.visible = false
	add_child(_fan)
	_pulse = Label3D.new()
	_pulse.text = "BREAK THE KNOTS!"
	_pulse.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pulse.no_depth_test = true
	_pulse.font_size = 64
	_pulse.outline_size = 16
	_pulse.pixel_size = 0.01
	_pulse.modulate = RootKnot.GLOW
	_pulse.outline_modulate = UiKit.INK
	if UiKit.font() != null:
		_pulse.font = UiKit.font()
	_pulse.position.y = 3.2
	_pulse.visible = false
	add_child(_pulse)
	_watch_hero.call_deferred()


func _watch_hero() -> void:
	var hero := Hero.current(get_tree()) if is_inside_tree() else null
	if hero != null and not hero.died.is_connected(calm):
		hero.died.connect(calm)


## The floor fan that shows where the sweep will pass.
static func _fan_mesh() -> ArrayMesh:
	var pen := MeshPen.new()
	var n := 14
	for i in n:
		var a := deg_to_rad(lerpf(-SWEEP_ARC, SWEEP_ARC, float(i) / float(n)))
		var b := deg_to_rad(lerpf(-SWEEP_ARC, SWEEP_ARC, float(i + 1) / float(n)))
		var pa := Vector3(sin(a), 0, -cos(a))
		var pb := Vector3(sin(b), 0, -cos(b))
		pen.quad(pa * 1.2, pb * 1.2, pb * SWEEP_REACH, pa * SWEEP_REACH, Vector3.UP, Color("#ff8a3a") if i % 2 else Color("#e0602a"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 0.42)
	return pen.commit(mat)


func _figure_height() -> float:
	return HEIGHT


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


func _alert_state() -> String:
	return "stalk"


func _can_stagger() -> bool:
	return false  # only a turned blow or the last knot brings him down


func _build_hitbox() -> void:
	pass  # rings, branches and the sweep do the hitting


func live_knots() -> int:
	return knots.filter(func(k: Variant) -> bool: return is_instance_valid(k) and not (k as RootKnot).is_broken()).size()


func smoke_on() -> bool:
	return smoke != null and is_instance_valid(smoke)


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	var stop := KapreBrain.interrupts(_state, info.source)
	var shielded := live_knots() > 0
	var hit := info.duplicate_info()
	if info.damage > 0:
		hit.damage = maxi(1, roundi(float(info.damage) * KapreBrain.damage_mult(_state, live_knots())))
	hit.knock = Vector3.ZERO
	if shielded:
		_pulse_t = 1.2
		Audio.sfx_at("block", global_position, 0.6, -3.0)
	super.take_hit(hit)
	if not _alive:
		return
	if stop:
		_enter("flinch")
	elif _state == "idle":
		_enter("stalk")


func on_timed_block() -> void:
	if _alive and KapreBrain.turned_by_block(_state):
		_enter("stagger")


## Teks's reveal takes the smoke off him, and he chokes on what is left.
func reveal(seconds: float) -> void:
	super.reveal(seconds)
	if smoke_on():
		smoke.clear()
		smoke = null
		if _alive and _state != "stagger":
			_enter("flinch")


func _decide(dist: float, _seen: bool) -> String:
	phase = KapreBrain.phase_for(hp, max_hp)
	return KapreBrain.decide(phase, _state, _state_time, dist, handled_phase, _next, _again, _tell_mult)


func _enter(next: String) -> void:
	var was := _state
	if next == "wind_stomp" and was == "stomp" or next == "wind_sweep" and was == "sweep":
		_again = false  # the second half of a double
	super._enter(next)
	var tell := next.begins_with("wind_")
	_label.visible = tell
	if tell:
		windup_started.emit()
	_fan.visible = next == "wind_sweep"
	var lk := _elook as KapreLook
	if lk == null:
		return
	if next != "wind_sweep" and next != "sweep":
		lk.twist(0.0)
	match next:
		"stalk":
			_show_boss_bar()
			lk.pose("walk")
			_next = KapreBrain.plan(phase, _n)
			_again = _next == "stomp2" or _next == "sweep"
		"wind_stomp":
			_face_target()
			lk.pose("stomp_up")
			voice(1.0, 2.0)
		"stomp":
			lk.pose("stomp")
			_stomp()
		"wind_branch":
			_face_target()
			lk.pose("reach")
			Audio.sfx_at("creak", global_position, 0.6, 5.0)
			_drop_branch()
		"branch":
			lk.pose("pull")
			_shake()
		"wind_smoke":
			_face_target()
			lk.pose("draw")
			Audio.sfx_at("kapre_puff", global_position, 1.0, 4.0)
		"smoke":
			lk.pose("blow")
			_blow_smoke()
		"wind_sweep":
			_face_target()
			lk.pose("sweep_back")
			lk.twist(-_side)
			voice(0.85, 2.0)
		"sweep":
			_swept = false
			lk.pose("sweep")
			lk.twist(_side)
			_side = -_side
			Audio.sfx_at("swing_heavy", global_position, 0.7, 3.0)
		"roar":
			handled_phase = phase
			_n = 0
			_next = KapreBrain.plan(phase, 0)
			lk.pose("roar")
			Audio.sfx_at("boss_roar", global_position, 0.75)
			_shake()
			_raise_knots()
		"stagger", "flinch":
			_clear_loose()
			lk.pose("down")
			if next == "flinch":
				Audio.sfx_at("cough", global_position, 0.55, 5.0)
			else:
				Audio.sfx_at("slam", global_position, 0.7)
				_shake()
		"recover":
			lk.pose("spent")
	if next in ["recover", "stagger", "flinch"] and (was.begins_with("wind_") or KapreBrain.ACTS.has(was)):
		_n += 1


func _show_boss_bar() -> void:
	if _boss_shown:
		return
	var lv := _level()
	if lv != null and lv.hud != null:
		lv.hud.show_boss(str(_def.get("name", "Kapre")), self)
		_boss_shown = true


func _level() -> Level:
	return get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null


func _shake() -> void:
	var lv := _level()
	if lv != null:
		lv.shake(Feedback.DIVE_SHAKE)


## Says something once a fight.
func _hint(key: String, text: String) -> void:
	var lv := _level()
	if lv != null and not _hinted.has(key):
		_hinted[key] = true
		lv._toast(text)


func _stomp() -> void:
	_shake()
	Audio.sfx_at("slam", global_position, 0.8, 3.0)
	if get_parent() == null or not is_inside_tree():
		return
	var ring := ShockRing.new()
	ring.damage_q = int(_def.get("damage_q", 3))
	ring.reach = RING_REACH
	ring.attacker = self
	get_parent().add_child(ring)
	ring.global_position = Vector3(global_position.x, home.y, global_position.z)
	_loose.append(ring)
	var lv := _level()
	if lv != null:
		lv.dust(global_position, 14, 2.2)


func _drop_branch() -> void:
	if get_parent() == null or not is_inside_tree():
		return
	var b := FallingBranch.new()
	b.attacker = self
	b.damage_q = int(_def.get("damage_q", 3)) + 1
	get_parent().add_child(b)
	var at := target.global_position if target != null and is_instance_valid(target) else home
	b.global_position = Vector3(at.x, home.y, at.z)
	_loose.append(b)


func _blow_smoke() -> void:
	Audio.sfx_at("gust_blow", global_position, 0.6, 4.0)
	if get_parent() == null or not is_inside_tree():
		return
	if smoke_on():
		smoke.clear()
	smoke = ArenaSmoke.new()
	smoke.radius = arena_radius
	var a := randf() * PI
	smoke.lane_dir = Vector3(cos(a), 0, sin(a))
	get_parent().add_child(smoke)
	smoke.global_position = home
	_hint("smoke", "Follow the fireflies: the air is clear there.")


func _raise_knots() -> void:
	_clear_knots()
	if get_parent() == null or not is_inside_tree():
		return
	for i in KNOTS:
		var a := TAU * float(i) / float(KNOTS) + 0.5 * float(phase)
		var k := RootKnot.new()
		get_parent().add_child(k)
		k.global_position = home + Vector3(cos(a), 0, sin(a)) * KNOT_RING
		k.broken.connect(_on_knot_broken)
		knots.append(k)
	Audio.sfx_at("root_grow", global_position, 0.7, 5.0)
	_hint("knots", "The knots feed him. Break them!")


func _on_knot_broken() -> void:
	if _alive and live_knots() == 0 and _state != "stagger":
		_enter("stagger")


func _clear_knots() -> void:
	for k in knots:
		if is_instance_valid(k):
			k.queue_free()
	knots.clear()


func _clear_loose() -> void:
	for n: Variant in _loose:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_loose.clear()


## The hero fell: the air clears and he goes back to the middle, as hurt as he was.
func calm() -> void:
	if not _alive:
		return
	_clear_loose()
	if smoke_on():
		smoke.clear()
	smoke = null
	if _state != "idle":
		_enter("stalk")
	global_position = Vector3(home.x - _off.x, global_position.y, home.z - _off.z)
	velocity = Vector3.ZERO


func _move(delta: float) -> void:
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	var flat := Vector3.ZERO
	var to := (target.global_position if target != null and is_instance_valid(target) else home) - global_position
	to.y = 0.0
	match _state:
		"stalk":
			_face_dir(to)
			if to.length() > 2.6:
				flat = to.normalized() * float(_def.get("speed", 2.6)) * speed_mult()
		"wind_sweep":
			if _state_time < 0.35:
				_face_dir(to)
		"sweep":
			_sweep_hits(to)
	var next := global_position + flat * delta - home
	next.y = 0.0
	if next.length() > KEEP:
		flat = Vector3.ZERO
	_knock_vel = Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()
	_pulse_t = maxf(0.0, _pulse_t - delta)
	_pulse.visible = _pulse_t > 0.0


## Whether the sweep passes over a place `to` away from him (flat), facing `forward`.
static func sweep_reaches(to: Vector3, forward: Vector3) -> bool:
	return to.length() < SWEEP_REACH and rad_to_deg(forward.angle_to(to)) < SWEEP_ARC


func _sweep_hits(to: Vector3) -> void:
	if _swept or _state_time < 0.1 or _state_time > 0.35:
		return
	var hero := target as Hero
	if hero == null or absf(hero.global_position.y - global_position.y) > 0.8 or not sweep_reaches(to, _forward()):
		return
	_swept = true
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 3)) + 1
	info.damage = 0
	info.knock = _forward().cross(Vector3.UP) * _side * 8.0
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	hero.take_hit(info)


func _die() -> void:
	_clear_loose()
	_clear_knots()
	if smoke_on():
		smoke.clear()
	smoke = null
	_fan.visible = false
	_pulse.visible = false
	Audio.sfx_at("kapre_voice", global_position, 0.8, 4.0)
	_sit_down()
	super._die()


func _sit_down() -> void:
	var lv := _level()
	if lv == null:
		return
	var goal := home
	if _rest.x >= 0 and lv.layout != null:
		goal = lv.layout.world_pos(_rest.x, _rest.y, float(LevelBuilder.floor_height(lv.layout.cell_at(_rest.x, _rest.y))))
	var r := KapreRest.new()
	get_parent().get_parent().add_child(r)
	r.setup(_def, HEIGHT, Vector3(global_position.x, home.y, global_position.z), _facing, goal)
