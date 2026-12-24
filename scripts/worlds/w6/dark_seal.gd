class_name DarkSeal
extends Area3D
## One of the six darkness seals (marker `seal`: `trial`, `r` metres, `foes` for a fight). Touching
## it starts its trial in the circle around it; finishing the trial breaks it, and a broken seal is
## a switch that stays on. Six trials, each finishable by every hero:
##   fight  beat what comes out of it, one wave after another
##   order  touch the four stones in the order they lit up
##   hold   stay in the inner circle while the floor goes off under you
##   motes  catch six runaway lights before the time is up
##   pulse  jump its shock ring, then strike while it is open; four times
##   sweep  light the four lamps while two dark arms go round
## Dying or walking away puts the trial back to its start.

signal broken

const LAYER_INTERACT := 32
const RADIUS := 5.0
const LEAVE := 3.5
const TRIALS: PackedStringArray = ["fight", "order", "hold", "motes", "pulse", "sweep"]
const HOLD_TIME := 13.0
const HOLD_RING := 3.2
const MOTES := 6
const MOTE_TIME := 16.0
const STONES := 4
const SHOW_EACH := 0.6
const PULSE_EVERY := 3.0
const PULSE_OPEN := 1.5
const PULSE_HITS := 4
const ARM_SPEED := 0.85
const ARM_HALF := 0.42
const TOUCH := 1.15
const DARK := Color("#c76bff")
const LIGHT := Color("#ffe9a8")
const HELP := {
	"fight": "Beat everything the seal sends.", "order": "Watch the stones, then touch them in the same order.",
	"hold": "Stay in the circle. Mind the floor.", "motes": "Catch the six lights before they fade.",
	"pulse": "Jump the ring, then strike the seal while it shines.", "sweep": "Light the four lamps. Don't let the arms touch you.",
}
const TINT := {"fight": "#ff5a4a", "order": "#6fd0ff", "hold": "#ffb347", "motes": "#8dff9a", "pulse": "#ff7ae0", "sweep": "#c8a2ff"}

var marker_id := ""
var trial := "fight"
var radius := RADIUS
var running := false
## How far the trial is: waves, stones, seconds, lights, strikes or lamps.
var done := 0
var order: Array[int] = []

var _broken := false
var _t := 0.0
var _shown := false
var _waves: Array = []
var _foes: Array[Enemy] = []
var _pieces: Array[Node3D] = []
var _lit: Array[bool] = []
var _arms: Node3D = null
var _arm_cd := 0.0
var _burst_t := 0.0
var _hit_cd := 0.0
var _open := false
var _ring: GlowRing = null
var _core: MeshInstance3D = null
var _beam: MeshInstance3D = null
var _label: Label3D = null
var _box: Hurtbox = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	trial = str(m.get("trial", "fight"))
	radius = float(m.get("r", RADIUS))
	_waves = m.get("foes", [])
	add_to_group("interactable")
	add_to_group("seal")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var tint := Color(str(TINT.get(trial, "#c76bff")))
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var bs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.55
	cyl.height = 2.6
	bs.shape = cyl
	bs.position.y = 1.3
	body.add_child(bs)
	add_child(body)
	var pen := MeshPen.new()
	W6Look.stele(pen, Color("#241a30"))
	var stone := MeshInstance3D.new()
	stone.mesh = pen.commit(Flora.material(Color.WHITE, 0.08))
	add_child(stone)
	var gp := MeshPen.new()
	W6Look.sigil(gp, maxi(0, TRIALS.find(trial)), tint)
	_core = MeshInstance3D.new()
	_core.mesh = gp.commit(Flora.material(Color.WHITE, 0.95))
	add_child(_core)
	_ring = GlowRing.make(HOLD_RING if trial == "hold" else radius, tint)
	add_child(_ring)
	_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.5
	bm.bottom_radius = 0.28
	bm.height = 26.0
	bm.radial_segments = 10
	bm.cap_top = false
	bm.cap_bottom = false
	_beam.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(LIGHT, 0.34)
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position.y = 14.0
	_beam.visible = false
	add_child(_beam)
	_label = Label3D.new()
	_label.modulate = tint.lightened(0.25)
	_label.outline_modulate = UiKit.INK
	_label.outline_size = 16
	_label.font_size = 64
	_label.pixel_size = 0.01
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 3.5
	if UiKit.font() != null:
		_label.font = UiKit.font()
	add_child(_label)
	_box = Hurtbox.new()
	_box.owner_node = self
	var hs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 2.6
	hs.shape = cap
	hs.position.y = 1.3
	_box.add_child(hs)
	add_child(_box)


func is_active() -> bool:
	return _broken


func prompt() -> String:
	return "Broken" if _broken else "Wake the seal"


func prompt_enabled() -> bool:
	return not _broken and not running


func interact(_hero: Hero) -> void:
	if prompt_enabled():
		begin()


## Starts (or restarts) the trial.
func begin() -> void:
	_clean()
	running = true
	done = 0
	_t = 0.0
	Audio.sfx_at("seal_wake", global_position, 1.0, 3.0)
	_toast(str(HELP.get(trial, "")))
	match trial:
		"fight":
			_send_wave()
		"order":
			order = shuffled(STONES, randi())
			_make_pieces(STONES, "stone")
			_shown = false
		"motes":
			_make_pieces(MOTES, "mote")
		"sweep":
			_make_pieces(STONES, "lamp")
			_make_arms()
		"pulse":
			_box.collision_layer = Hurtbox.LAYER_ENEMY_HIT


## 0..n-1 in a seeded order.
static func shuffled(n: int, p_seed: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var out: Array[int] = []
	for i in n:
		out.insert(rng.randi_range(0, out.size()), i)
	return out


## Whether a point `flat` from the middle is under one of two arms turned to `angle`.
static func arm_hits(flat: Vector2, angle: float, reach: float) -> bool:
	var d := Vector2(cos(angle), sin(angle))
	return flat.length() <= reach and flat.length() > 0.8 and absf(flat.cross(d)) <= ARM_HALF


## Breaks it now (the end of a trial, tests).
func break_seal() -> void:
	if _broken:
		return
	_clean()
	_broken = true
	_core.visible = false
	_ring.visible = false
	_beam.visible = true
	_label.text = ""
	Audio.sfx_at("seal_break", global_position, 1.0, 5.0)
	var lv := _level()
	if lv != null:
		lv.shake(Feedback.DIVE_SHAKE)
		lv.sparks(global_position + Vector3.UP * 1.5, LIGHT)
		lv.dust(global_position + Vector3.UP, 18, 2.0)
	broken.emit()


## Gives the trial up: everything back as it was.
func reset() -> void:
	if running:
		_clean()
		Audio.sfx_at("wither", global_position, 0.7)


func take_hit(info: HitInfo) -> void:
	if not running or info == null:
		return
	if trial != "pulse" or _hit_cd > 0.0:
		return
	if not _open:
		Audio.sfx_at("block", global_position, 1.2)
		return
	_hit_cd = PULSE_OPEN  # one strike an opening
	done += 1
	Audio.sfx_at("seal_hit", global_position, 0.8 + 0.15 * float(done))
	if done >= PULSE_HITS:
		break_seal()


func _physics_process(delta: float) -> void:
	_core.rotation.y += delta * (2.6 if running else 0.5)
	if not running:
		return
	_t += delta
	_hit_cd = maxf(0.0, _hit_cd - delta)
	var hero := Hero.current(get_tree())
	if hero == null or hero.state == Hero.State.DEAD:
		reset()
		return
	var flat := hero.global_position - global_position
	flat.y = 0.0
	if flat.length() > radius + LEAVE:
		_toast("The seal settles again.")
		reset()
		return
	match trial:
		"fight":
			_tick_fight()
		"order":
			_tick_order(hero)
		"hold":
			_tick_hold(delta, hero)
		"motes":
			_tick_motes(hero)
		"pulse":
			_tick_pulse()
		"sweep":
			_tick_sweep(delta, hero)


func _tick_fight() -> void:
	for e in _foes:
		if is_instance_valid(e) and e.is_alive():
			return
	done += 1
	if done >= _waves.size():
		break_seal()
	else:
		_send_wave()


func _send_wave() -> void:
	_foes.clear()
	var lv := _level()
	var wave: Array = _waves[done] if done < _waves.size() and _waves[done] is Array else []
	_label.text = "%d / %d" % [done + 1, _waves.size()]
	if lv == null:
		return
	for i in wave.size():
		var a := TAU * float(i) / float(wave.size()) + 0.7
		var e: Enemy = lv.spawn_enemy(str(wave[i]), global_position + Vector3(cos(a), 0.05, sin(a)) * radius * 0.6)
		if e != null:
			e.alert()
			lv.dust(e.global_position + Vector3.UP * 0.4, 8, 1.0)
			_foes.append(e)


func _tick_order(hero: Hero) -> void:
	if not _shown:  # show the order, one stone at a time
		var k := floori((_t - 0.8) / SHOW_EACH)
		for i in _pieces.size():
			_light(i, k >= 0 and k < STONES and order[k] == i and fmod(_t - 0.8, SHOW_EACH) < SHOW_EACH * 0.8)
		if k >= STONES:
			_shown = true
			_label.text = "0 / %d" % STONES
		else:
			_label.text = "..."
		return
	for i in _pieces.size():
		if _lit[i] or _flat(hero, _pieces[i]) > TOUCH:
			continue
		if order[done] == i:
			_light(i, true)
			done += 1
			_label.text = "%d / %d" % [done, STONES]
			Audio.sfx_at("seal_hit", _pieces[i].global_position, 0.8 + 0.15 * float(done))
			if done >= STONES:
				break_seal()
				return
		else:
			_toast("Not that one. Watch again.")
			Audio.sfx_at("wither", global_position, 1.3)
			done = 0
			_t = -0.6  # time to step off before it shows again
			_shown = false
		return


func _tick_hold(delta: float, hero: Hero) -> void:
	var inside := _ring.holds(hero.global_position)
	if not inside:
		_t = maxf(0.0, _t - 3.0 * delta)  # _t is the time held; stepping out drains it
	_ring.set_fill(_t / HOLD_TIME)
	_label.text = "%d" % ceili(HOLD_TIME - _t)
	_burst_t -= delta
	if _burst_t <= 0.0:
		_burst_t = 1.5 - 0.5 * _t / HOLD_TIME
		var at := hero.global_position if inside else global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
		at.y = global_position.y
		DarkBurst.at(get_parent(), at, 1.5, 1.0, 1, self)
	if _t >= HOLD_TIME:
		break_seal()


func _tick_motes(hero: Hero) -> void:
	var left := MOTE_TIME - _t
	_label.text = "%d" % ceili(left)
	for i in _pieces.size():
		if _lit[i]:
			continue
		var a := TAU * float(i) / float(MOTES) + _t * (0.5 if i % 2 else -0.4)
		var r := radius * (0.6 + 0.3 * sin(_t * 1.1 + float(i) * 2.0))
		_pieces[i].position = Vector3(cos(a) * r, 0.7 + 0.2 * sin(_t * 3.0 + float(i)), sin(a) * r)
		if _flat(hero, _pieces[i]) < TOUCH:
			_lit[i] = true
			_pieces[i].visible = false
			done += 1
			Audio.sfx_at("seal_hit", _pieces[i].global_position, 0.8 + 0.12 * float(done))
	if done >= MOTES:
		break_seal()
	elif left <= 0.0:
		_toast("They got away. Try again.")
		reset()


func _tick_pulse() -> void:
	var p := fmod(_t, PULSE_EVERY)
	var was := _open
	_open = _t > 0.9 and p >= 0.9 and p < 0.9 + PULSE_OPEN and _hit_cd <= 0.0
	if not was and _open and _hit_cd <= 0.0:
		var ring := ShockRing.new()
		ring.damage_q = 2
		ring.reach = radius
		ring.attacker = self
		get_parent().add_child(ring)
		ring.global_position = global_position
		Audio.sfx_at("dark_burst", global_position, 1.3)
	_ring.set_fill(p / 0.9 if p < 0.9 else 0.0)
	_core.scale = Vector3.ONE * (1.5 if _open else 0.9)
	_label.text = "NOW!" if _open else "%d / %d" % [done, PULSE_HITS]


func _tick_sweep(delta: float, hero: Hero) -> void:
	_arms.rotation.y -= ARM_SPEED * delta
	_arm_cd = maxf(0.0, _arm_cd - delta)
	var d := hero.global_position - global_position
	if _t > 1.2 and _arm_cd <= 0.0 and d.y < 1.0 and arm_hits(Vector2(d.x, d.z), -_arms.rotation.y, radius):
		_arm_cd = 1.2
		var info := HitInfo.new()
		info.damage_q = 2
		info.damage = 0
		info.from_pos = global_position
		info.unblockable = true
		info.attacker = self
		hero.take_hit(info)
		for i in _pieces.size():  # a touch puts one lamp out
			if _lit[i]:
				_light(i, false)
				done -= 1
				break
	for i in _pieces.size():
		if not _lit[i] and _flat(hero, _pieces[i]) < TOUCH:
			_light(i, true)
			done += 1
			Audio.sfx_at("seal_hit", _pieces[i].global_position, 0.8 + 0.15 * float(done))
	_label.text = "%d / %d" % [done, STONES]
	if done >= STONES:
		break_seal()


func _flat(hero: Hero, n: Node3D) -> float:
	var d := hero.global_position - n.global_position
	return Vector2(d.x, d.z).length()


func _make_pieces(n: int, kind: String) -> void:
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var p := Node3D.new()
		p.position = Vector3(cos(a), 0, sin(a)) * radius * 0.78
		var pen := MeshPen.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		match kind:
			"stone":
				pen.box(Vector3(0, 0.12, 0), Vector3(1.3, 0.24, 1.3), Color("#3a3046"))
			"lamp":
				pen.tube([Vector3.ZERO, Vector3(0, 0.9, 0)], 0.16, 0.1, 6, Color("#3a3046"))
			_:
				pass
		if pen.size() > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.1))
			p.add_child(mi)
		var gp := MeshPen.new()
		var tint := Color(str(TINT[trial]))
		if kind == "stone":
			gp.box(Vector3(0, 0.27, 0), Vector3(0.9, 0.08, 0.9), tint)
		else:
			gp.blob(Vector3(0, 1.1 if kind == "lamp" else 0.0, 0), Vector3.ONE * 0.24, tint, Color.WHITE, rng, 0.05, 0.9, 8, 5)
		var g := MeshInstance3D.new()
		g.name = "Glow"
		g.mesh = gp.commit(Flora.material(Color.WHITE, 1.0))
		p.add_child(g)
		add_child(p)
		_pieces.append(p)
		_lit.append(false)
		if kind != "mote":
			_light(i, false)


func _light(i: int, on: bool) -> void:
	_lit[i] = on
	(_pieces[i].get_node("Glow") as Node3D).visible = on


func _make_arms() -> void:
	_arms = Node3D.new()
	var pen := MeshPen.new()
	for s: float in [-1.0, 1.0]:
		pen.tube([Vector3(0.6 * s, 0.75, 0), Vector3(radius * 0.6 * s, 0.55, 0), Vector3(radius * s, 0.5, 0)], 0.3, 0.14, 7, Color("#5a1f7a"), 0.5, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.7))
	_arms.add_child(mi)
	add_child(_arms)


func _clean() -> void:
	running = false
	_open = false
	done = 0
	for e in _foes:
		if is_instance_valid(e) and e.is_alive():
			e.die()
	_foes.clear()
	for p in _pieces:
		p.queue_free()
	_pieces.clear()
	_lit.clear()
	if _arms != null:
		_arms.queue_free()
		_arms = null
	_ring.set_fill(0.0)
	_core.scale = Vector3.ONE
	_label.text = ""
	_box.set_deferred("collision_layer", 0)


func _toast(text: String) -> void:
	var lv := _level()
	if lv != null and text != "":
		lv._toast(text)


func _level() -> Level:
	return get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
