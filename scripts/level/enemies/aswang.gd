class_name Aswang
extends Enemy
## The Aswang, World 1's boss (brain "boss_aswang", decisions in AswangBrain). It flies HOVER
## m up and circles the arena edge (`stalk`); a big red flash and "SCREECH" label is the tell
## and locks the dive target (`screech`); the `dive` is a straight line at DIVE_SPEED with a
## damage_q 4 hitbox (Totoy blocks it, and a timed block staggers it); then it lands at ground
## height for the `recover` window so every hero's melee reaches it.
##
## Entering P2 douses every spirit_lantern_post in the arena (they can be re-lit) and summons 2
## ShadowDoubles (P3: 3). They copy its movement around the arena and dive with the same tells
## for damage_q 2; one hit dispels one. They come back DOUBLE_RESPAWN s after all are gone while
## P2/P3 last. The real body is always identifiable:
##   - only it has a blob shadow on the floor (and casts real shadows);
##   - only it is in "lockable";
##   - Teks's reveal marks it with a "!" for MARK_TIME s;
##   - a spark hit lights it (emissive outline) for SPARK_TIME s.
## It drops nothing: the arena's `heart` and `key_item` (spirit_lantern) markers are held back
## (`hidden_until_boss`) until it dies, so both stay one-time through save.opened.

const HOVER := 2.5
const DIVE_SPEED := 14.0
const ARENA_RADIUS := 7.0
const MARK_TIME := 6.0
const SPARK_TIME := 3.0
const DOUBLE_RESPAWN := 10.0
const SHADOW_RADIUS := 0.9
const CLIMB_SPEED := 6.0
const EYES := Color("#ff2a2a")
const MARK_COLOR := Color("#9fe8ff")
const SCREECH_COLOR := Color("#ff3030")

var phase := 1
## The last phase whose entry (douse / summon) has played.
var handled_phase := 1
## Arena centre on the ground (its spawn point), and the stalk circle's radius.
var home := Vector3.ZERO
var arena_radius := ARENA_RADIUS
var dive_target := Vector3.ZERO
var doubles: Array[ShadowDouble] = []

var _angle := 0.0
var _arrived := false
var _mark_t := 0.0
var _spark_t := 0.0
var _respawn_t := -1.0
var _windup_mult := 1.0
var _glowing := false
var _boss_shown := false
var _shadow: MeshInstance3D = null
var _mark: Label3D = null
var _screech: Label3D = null


## The level marker's `radius` (m) sets the stalk circle.
func configure(m: Dictionary) -> void:
	arena_radius = maxf(2.0, float(m.get("radius", ARENA_RADIUS)))


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	if str(SaveGame.setting("difficulty", "normal")) == "story":
		_windup_mult = STORY_WINDUP
	home = global_position
	_angle = 0.0
	_shadow = blob_shadow()
	add_child(_shadow)
	_mark = _make_label("!", MARK_COLOR, 120, 2.4)
	_mark.name = "RealMark"
	add_child(_mark)
	_screech = _make_label("SCREECH", SCREECH_COLOR, 64, 2.1)
	_screech.name = "Screech"
	add_child(_screech)
	global_position = home + Vector3.UP * HOVER


## A dark disc that stays on the floor under the body: only the real Aswang has one.
static func blob_shadow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	var cm := CylinderMesh.new()
	cm.top_radius = SHADOW_RADIUS
	cm.bottom_radius = SHADOW_RADIUS
	cm.height = 0.02
	cm.radial_segments = 20
	cm.rings = 1
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	return mi


func _make_label(text: String, colour: Color, size: int, y: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = colour
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = size
	l.outline_size = 12
	l.pixel_size = 0.01
	l.position = Vector3(0, y, 0)
	l.visible = false
	return l


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


## Poise-immune while putting out the lanterns or calling the doubles.
func _can_stagger() -> bool:
	return _state != "douse" and _state != "summon_doubles"


## The dive hitbox is the body itself.
func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.4, 1.4)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.6, 0)


func _build_figure() -> void:
	build_look(_figure, _def)
	_collect_meshes()


## Long wild hair, bat wings, claws and red eyes over the placeholder chibi (shared with the
## doubles, which must look the same).
static func build_look(fig: Figure, def: Dictionary) -> void:
	var color := Color.html(str(def.get("color", "#3a1f2e")))
	fig.setup(color, 1.3)
	var body := fig.body()
	var head_y := 0.7 + Figure.HEAD_RADIUS - 0.08
	var hair := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.62, 0.8, 0.3)
	hair.mesh = hb
	hair.material_override = Toon.material(color.darkened(0.45))
	hair.position = Vector3(0, head_y - 0.25, 0.16)
	body.add_child(hair)
	for side: float in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var wm := PrismMesh.new()
		wm.size = Vector3(0.9, 0.7, 0.05)
		wing.mesh = wm
		wing.material_override = Toon.material(color.darkened(0.25))
		wing.position = Vector3(0.62 * side, 0.55, 0.12)
		wing.rotation = Vector3(0, 0, deg_to_rad(-80.0 * side))
		body.add_child(wing)
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.05
		em.height = 0.1
		eye.mesh = em
		eye.material_override = Toon.material(EYES, false, EYES)
		eye.position = Vector3(0.1 * side, head_y + 0.03, -Figure.HEAD_RADIUS + 0.02)
		body.add_child(eye)
		var claw := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.05
		cm.height = 0.25
		claw.mesh = cm
		claw.material_override = Toon.material(Color("#d8d0c0"))
		claw.position = Vector3(0.32 * side, 0.2, -0.12)
		claw.rotation = Vector3(deg_to_rad(-60.0), 0, 0)
		body.add_child(claw)


## Teks's reveal: the "!" marker for MARK_TIME s (and the base state label).
func reveal(seconds: float) -> void:
	super.reveal(seconds)
	_mark_t = MARK_TIME


func is_marked() -> bool:
	return _mark_t > 0.0


func mark_time() -> float:
	return _mark_t


func is_spark_lit() -> bool:
	return _spark_t > 0.0


func spark_time() -> float:
	return _spark_t


func has_blob_shadow() -> bool:
	return _shadow != null and _shadow.visible


func living_doubles() -> Array[ShadowDouble]:
	var out: Array[ShadowDouble] = []
	for d in doubles:
		if is_instance_valid(d) and d.is_alive():
			out.append(d)
	return out


func take_hit(info: HitInfo) -> void:
	if not _alive or info == null:
		return
	super.take_hit(info)
	if _alive and info.element == "spark":
		_spark_t = SPARK_TIME
	if _alive and _state == "idle":
		_enter("stalk")  # a long shot from outside its range still starts the fight


## A Totoy timed block during the dive staggers it (it falls into the recover window after).
func on_timed_block() -> void:
	if _alive and _state == "dive" and _can_stagger():
		_enter("stagger")


## The dive's HitInfo (the dive hitbox fires it; tests deliver it directly).
func dive_hit() -> HitInfo:
	var info := HitInfo.new()
	info.damage_q = int(_def.get("damage_q", 4))
	info.damage = 0
	info.knock = (dive_target - global_position).normalized() * 5.0 if dive_target != global_position else Vector3.ZERO
	info.from_pos = global_position
	info.team = "enemy"
	info.attacker = self
	return info


func _decide(dist: float, _seen: bool) -> String:
	phase = AswangBrain.phase_for(hp, max_hp)
	return AswangBrain.decide(phase, _state, _state_time, dist, handled_phase, _arrived, _windup_mult)


func _enter(next: String) -> void:
	super._enter(next)
	match next:
		"stalk":
			_show_screech(false)
			_show_boss_bar()
			_angle = atan2(global_position.z - home.z, global_position.x - home.x)
		"screech":
			_show_screech(true)
			_face_target()
			dive_target = _target_ground()
			windup_started.emit()
			_sfx("boss_roar")
		"dive":
			_show_screech(false)
			_arrived = false
			_face_dir(dive_target - global_position)
			_hitbox.fire(dive_hit(), AswangBrain.DIVE_MAX)
		"recover":
			_hitbox.cancel()
			_show_screech(false)
		"stagger":
			_show_screech(false)
		"douse":
			# handled_phase moves on only once the doubles are summoned, so nothing between
			# here and summon_doubles can skip them.
			_show_screech(false)
			douse_lanterns()
		"summon_doubles":
			handled_phase = maxi(handled_phase, phase)
			spawn_doubles(AswangBrain.doubles_for(phase))
	for d in living_doubles():
		d.mirror(next)


## Puts out every spirit lantern post in the arena.
func douse_lanterns() -> int:
	var n := 0
	if not is_inside_tree():
		return n
	for p in get_tree().get_nodes_in_group("spirit_lantern_post"):
		if p is SpiritLanternPost and (p as Node3D).global_position.distance_to(home) <= arena_radius + 6.0:
			if (p as SpiritLanternPost).lit:
				n += 1
			(p as SpiritLanternPost).douse()
	return n


## Replaces the doubles with `n` new ones spread round the arena from the real body.
func spawn_doubles(n: int) -> void:
	for d in living_doubles():
		d.dispel()
	doubles.clear()
	_respawn_t = -1.0
	var parent := get_parent()
	if parent == null or n <= 0:
		return
	for k in n:
		var d := ShadowDouble.new()
		d.name = "ShadowDouble"
		d.setup("aswang")
		d.boss = self
		d.offset_angle = TAU * float(k + 1) / float(n + 1)
		d.target = target
		d.position = home + (global_position - home).rotated(Vector3.UP, d.offset_angle)
		parent.add_child(d, true)
		d.died.connect(_on_double_gone)
		doubles.append(d)
		d.mirror(_state)


func _on_double_gone() -> void:
	if living_doubles().is_empty() and _alive and phase >= 2:
		_respawn_t = DOUBLE_RESPAWN


func _show_screech(on: bool) -> void:
	if _screech != null:
		_screech.visible = on
	_red_flash(on)


## The screech's big red flash over the figure (restored afterwards).
func _red_flash(on: bool) -> void:
	if on:
		var red := Toon.material(SCREECH_COLOR, true, SCREECH_COLOR)
		for m in _meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_override = red
	else:
		_restore_materials()
		_glowing = false


func _show_boss_bar() -> void:
	if _boss_shown or not is_inside_tree():
		return
	var level := get_tree().get_first_node_in_group("level")
	var hud: Variant = level.get("hud") if level != null else null
	if hud is HUD3D:
		(hud as HUD3D).show_boss(str(_def.get("name", "Aswang")), self)
		_boss_shown = true


func _target_ground() -> Vector3:
	if target == null or not is_instance_valid(target):
		return Vector3(global_position.x, home.y, global_position.z)
	var p := target.global_position
	return Vector3(p.x, home.y, p.z)


func _sfx(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("sfx"):
		audio.call("sfx", sound)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _alive:
		return
	_mark_t = maxf(0.0, _mark_t - delta)
	_spark_t = maxf(0.0, _spark_t - delta)
	if _mark != null:
		_mark.visible = _mark_t > 0.0
	_update_glow()
	if _shadow != null and _shadow.is_inside_tree():
		_shadow.global_position = Vector3(global_position.x, home.y + 0.03, global_position.z)
	if _respawn_t > 0.0:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			_respawn_t = -1.0
			if phase >= 2:
				spawn_doubles(AswangBrain.doubles_for(phase))


## The spark's emissive outline while SPARK_TIME lasts (the screech flash wins while it shows).
func _update_glow() -> void:
	var want := _spark_t > 0.0 and _state != "screech"
	if want == _glowing:
		return
	_glowing = want
	if want:
		var col := Color.html(str(_def.get("color", "#3a1f2e")))
		var lit := Toon.material(col.lightened(0.2), true, MARK_COLOR * 0.7)
		for m in _meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_override = lit
	else:
		_restore_materials()


func _move(delta: float) -> void:
	var p := global_position
	match _state:
		"stalk":
			var spd := float(_def.get("speed", 5.0)) * speed_mult() * (1.0 + 0.15 * float(phase - 1))
			_angle += spd / maxf(arena_radius, 0.1) * delta
			var spot := home + Vector3(cos(_angle), 0.0, sin(_angle)) * arena_radius + Vector3.UP * HOVER
			p = p.move_toward(spot, spd * 2.0 * delta)
			_face_target()
		"screech":
			_face_target()
		"dive":
			var step := DIVE_SPEED * delta
			if p.distance_to(dive_target) <= step:
				p = dive_target
				_arrived = true
			else:
				p = p.move_toward(dive_target, step)
		"recover", "stagger", "dead":
			p.y = move_toward(p.y, home.y, CLIMB_SPEED * 1.5 * delta)
		_:
			p.y = move_toward(p.y, home.y + HOVER, CLIMB_SPEED * delta)
	_knock_vel = Vector3.ZERO  # it doesn't get knocked about
	velocity = Vector3.ZERO
	global_position = p


## Death: the doubles go with it, a scream, then the base sink. Level reveals the rewards.
func _die() -> void:
	for d in living_doubles():
		d.dispel()
	doubles.clear()
	_respawn_t = -1.0
	_show_screech(false)
	if _shadow != null:
		_shadow.visible = false
	if _mark != null:
		_mark.visible = false
	var scream := _make_label("AIEEEE!", SCREECH_COLOR, 72, 2.6)
	scream.visible = true
	add_child(scream)
	_sfx("boss_roar")
	super._die()
	# Sink to the floor wherever it fell (the base tween sinks the figure into it).
	create_tween().tween_property(self, "global_position:y", home.y, 0.4)
