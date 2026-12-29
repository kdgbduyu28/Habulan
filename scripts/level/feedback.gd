class_name Feedback
extends Node
## Combat feel for a Level (not an autoload; Level owns one and kits and enemies reach it
## through Level, so a Level without one just skips the effects):
##   - hit_stop(seconds): Engine.time_scale drops to STOP_SCALE for `seconds` of real time.
##     It never stacks, is skipped while the tree is paused, and always restores the scale;
##   - shake(amplitude): the camera's h/v offset (never the spring arm) jitters and decays over
##     SHAKE_TIME, only while settings.shake is on;
##   - sparks(pos, colour): a one-shot CPUParticles3D burst (Compatibility-safe) that frees itself;
##   - hurt_flash(): a red edge vignette for HURT_TIME;
##   - hero_hit(target, info, at) (static): what a landed hero hit shows and plays.

const STOP_SCALE := 0.05
const MELEE_STOP := 0.05
const TIMED_STOP := 0.09
## Pause (real seconds) and shake (m) of a landed blow by HitInfo.weight, and what a kill adds.
const STOPS := [0.045, 0.075, 0.11]
const SHAKES := [0.02, 0.05, 0.10]
const KILL_STOP := 0.04
const SHAKE_TIME := 0.25
const HEAVY_SHAKE := 0.08
const HIT_SOUNDS := ["hit_light", "hit_finisher", "hit_heavy"]
const HURT_SHAKE := 0.15
const DIVE_SHAKE := 0.25
const SPARK_COUNT := 8
const SPARK_TIME := 0.25
const HURT_TIME := 0.25
const WHITE := Color(1, 1, 1)
const GOLD := Color("#f2c94c")
const ORANGE := Color("#ff9a3c")
const PURPLE := Color("#a46bff")
## Meshes that never flash (the Aswang's floor shadow).
const NO_FLASH: PackedStringArray = ["BlobShadow"]

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.85, 0.05, 0.05, 1.0);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float edge = smoothstep(0.45, 1.25, length(d));
	COLOR = vec4(tint.rgb, tint.a * edge * strength);
}
"""

const STAR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float age = 0.0;
uniform float turn = 0.0;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) + turn;
	float spikes = 0.35 + 0.65 * pow(abs(cos(a * 2.5)), 6.0);
	float reach = spikes * (0.45 + 0.55 * age);
	float star = smoothstep(reach, reach * 0.3, r) * (1.0 - age);
	float ring = smoothstep(0.12, 0.0, abs(r - (0.25 + 0.7 * age))) * (1.0 - age) * 0.6;
	ALBEDO = mix(tint.rgb, vec3(1.0), star * 0.7);
	ALPHA = clamp(star + ring, 0.0, 1.0);
}
"""
static var _star: Shader = null

## The camera whose offsets shake (FollowCamera.camera); may be null.
var camera: Camera3D = null
## Hit-stop is skipped under GUT (it would slow every other test's physics) unless a test
## turns this on.
var allow_under_test := false

var _stopping := false
var _restore_scale := 1.0
var _shake_amp := 0.0
var _shake_left := 0.0
var _last_us := 0
var _layer: CanvasLayer = null
var _vignette: ColorRect = null
var _vignette_tween: Tween = null


func _init() -> void:
	name = "Feedback"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_last_us = Time.get_ticks_usec()


func _exit_tree() -> void:
	_end_stop()
	_set_offset(Vector2.ZERO)


# --- hit-stop ---------------------------------------------------------------------------------

## Freezes the game to STOP_SCALE for `seconds` of real time. False when skipped (another stop
## is running, the tree is paused, not in the tree, or under GUT without allow_under_test).
func hit_stop(seconds: float) -> bool:
	if _stopping or seconds <= 0.0 or not is_inside_tree() or get_tree().paused:
		return false
	if _under_test() and not allow_under_test:
		return false
	_stopping = true
	_restore_scale = Engine.time_scale if Engine.time_scale > STOP_SCALE else 1.0
	Engine.time_scale = STOP_SCALE
	# process_always, ignore_time_scale: real seconds, even while slowed or paused.
	get_tree().create_timer(seconds, true, false, true).timeout.connect(_end_stop)
	return true


func is_stopping() -> bool:
	return _stopping


func _end_stop() -> void:
	if not _stopping:
		return
	_stopping = false
	Engine.time_scale = _restore_scale


static func _under_test() -> bool:
	var loop := Engine.get_main_loop()
	if not loop is SceneTree:
		return false
	var g: Node = (loop as SceneTree).root.get_node_or_null("Game")
	return g != null and bool(g.get("under_test"))


# --- camera shake -----------------------------------------------------------------------------

## Shakes the camera offset by up to `amplitude` m, decaying over SHAKE_TIME. A bigger shake
## replaces a smaller one still running. Nothing while settings.shake is off.
func shake(amplitude: float) -> void:
	if amplitude <= 0.0 or not bool(SaveGame.setting("shake", true)):
		return
	if _shake_left > 0.0 and _shake_amp * (_shake_left / SHAKE_TIME) >= amplitude:
		return
	_shake_amp = amplitude
	_shake_left = SHAKE_TIME


## The current shake strength (0 when still).
func shake_amplitude() -> float:
	return _shake_amp * (_shake_left / SHAKE_TIME) if _shake_left > 0.0 else 0.0


func _process(_delta: float) -> void:
	# Real time, so a hit-stop doesn't stretch the shake.
	var now := Time.get_ticks_usec()
	var real := clampf(float(now - _last_us) / 1000000.0, 0.0, 0.1)
	_last_us = now
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(0.0, _shake_left - real)
	var a := shake_amplitude()
	if a <= 0.0:
		_shake_amp = 0.0
		_set_offset(Vector2.ZERO)
		return
	var ang := randf() * TAU
	_set_offset(Vector2(cos(ang), sin(ang)) * a * randf_range(0.5, 1.0))


func _set_offset(o: Vector2) -> void:
	if camera != null and is_instance_valid(camera):
		camera.h_offset = o.x
		camera.v_offset = o.y


# --- sparks -----------------------------------------------------------------------------------

## A one-shot burst of SPARK_COUNT particles over SPARK_TIME in `colour` at world `pos`. It is a
## child of this node (no 3D parent, so its position is global) and frees itself.
func sparks(pos: Vector3, colour: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.one_shot = true
	p.amount = SPARK_COUNT
	p.lifetime = SPARK_TIME
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	p.color = colour
	p.mesh = _spark_mesh()
	p.position = pos
	add_child(p)
	p.emitting = true
	if is_inside_tree():
		get_tree().create_timer(SPARK_TIME + 0.15, true).timeout.connect(p.queue_free)
	return p


static var _spark: BoxMesh = null


## Shared and kept: a material's shader is dropped with its last user, and compiling it again
## (on the web, a freeze) would come with every hit.
static func _spark_mesh() -> BoxMesh:
	if _spark == null:
		_spark = BoxMesh.new()
		_spark.size = Vector3(0.07, 0.07, 0.07)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color.WHITE
		_spark.material = mat
	return _spark


## The level's world, for effects only it has (warm_up).
var world_pack: WorldPack = null

## How many drawn frames the effects are kept in view by warm_up().
const WARM_FRAMES := 12


## Draws every combat effect once, too small to see, in front of `camera`. A browser or phone
## compiles an effect the first time it is drawn, which would otherwise freeze the first fight.
func warm_up(camera: Camera3D) -> void:
	if camera == null or DisplayServer.get_name() == "headless":
		return
	_make_vignette()  # drawn for these frames at no strength at all
	for i in WARM_FRAMES:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(camera) or not camera.is_inside_tree():
			return
		# Again every few frames: a slow first frame could use up a short effect before it is drawn.
		if i % 3 == 2:
			_draw_specks(camera.global_position - camera.global_basis.z * 3.0)
	if _vignette_tween == null:
		_vignette.visible = false


func _draw_specks(at: Vector3) -> void:
	var tiny := Vector3.ONE * 0.002
	var before := get_children()
	sparks(at, WHITE)
	impact(at, WHITE, tiny.x)
	dust(at, 2, 0.01)
	var trail := SwingTrail.new()
	add_child(trail)
	trail.show_speck(at)
	var white := MeshInstance3D.new()
	white.mesh = _spark_mesh()
	white.material_overlay = _white_material()
	add_child(white)
	# The see-through plain material: boss veils, shadows, aim lines.
	var clear := MeshInstance3D.new()
	clear.mesh = _spark_mesh()
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1, 1, 1, 0.3)
	clear.material_override = glass
	var extra: Array[Node3D] = [clear]
	if world_pack != null:
		extra.append_array(world_pack.warm_effects())
	for n in extra:
		if n.get_parent() == null:
			add_child(n)
	for c in get_children():
		if not before.has(c) and c is Node3D and c != trail:
			(c as Node3D).scale = tiny
			(c as Node3D).global_position = at
			if c is CPUParticles3D:
				# Its bits don't shrink with it, and would hang about the hero in an opening talk.
				var p := c as CPUParticles3D
				p.scale_amount_min = tiny.x
				p.scale_amount_max = tiny.x * 2.0
				p.initial_velocity_min = 0.0
				p.initial_velocity_max = 0.0
	for n: Node in [trail, white] + extra:
		get_tree().create_timer(0.3, true).timeout.connect(n.queue_free)


## Spark colour for a hit: white melee (and shots and cards), gold lid, orange spark, purple
## for the other spells.
static func spark_colour(info: HitInfo) -> Color:
	if info == null:
		return WHITE
	if info.element == "spark":
		return ORANGE
	match info.source:
		"lid":
			return GOLD
		"spell":
			return PURPLE
	return WHITE


## A star of light where a blow lands, `size` m across, gone in a tenth of a second.
func impact(pos: Vector3, colour: Color, size: float) -> void:
	if not is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Impact"
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _star == null:
		_star = Shader.new()
		_star.code = STAR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _star
	m.set_shader_parameter("tint", colour)
	m.set_shader_parameter("turn", randf() * TAU)
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3.ONE * size
	add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("age", v), 0.0, 1.0, 0.12)
	tw.tween_callback(mi.queue_free)


static var _puff: Mesh = null


## `count` soft puffs of dust rolling out from `pos`, `spread` m/s.
func dust(pos: Vector3, count: int, spread := 1.1) -> void:
	if not is_inside_tree() or count <= 0:
		return
	if _puff == null:
		_puff = Ambience._mote_mesh(0.0)
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = count
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = spread * 0.5
	p.initial_velocity_max = spread
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.55
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.mesh = _puff
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.72, 0.66, 0.56, 0.5), Color(0.72, 0.66, 0.56, 0.0)])
	p.color_ramp = g
	p.position = pos + Vector3.UP * 0.1
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.8, true).timeout.connect(p.queue_free)


# --- hurt flash -------------------------------------------------------------------------------

func _make_vignette() -> void:
	if _vignette != null:
		return
	_layer = CanvasLayer.new()
	_layer.name = "HurtFlash"
	_layer.layer = 25
	_vignette = ColorRect.new()
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_vignette.material = sm
	_layer.add_child(_vignette)
	add_child(_layer)


## A red vignette round the screen edge that fades over HURT_TIME.
func hurt_flash() -> void:
	if not is_inside_tree():
		return
	_make_vignette()
	var mat := _vignette.material as ShaderMaterial
	mat.set_shader_parameter("strength", 1.0)
	_vignette.visible = true
	if _vignette_tween != null:
		_vignette_tween.kill()
	_vignette_tween = create_tween()
	_vignette_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter("strength", v),
			1.0, 0.0, HURT_TIME)
	_vignette_tween.tween_callback(func() -> void: _vignette.visible = false)


func hurt_flash_strength() -> float:
	if _vignette == null or not _vignette.visible:
		return 0.0
	return float((_vignette.material as ShaderMaterial).get_shader_parameter("strength"))


# --- landed hero hits -------------------------------------------------------------------------

## A hero hit landed on `target` (an Enemy or a puzzle Hurtbox owner) at world `at`: the target
## flashes white for a frame (the visual twin of the hit sound), sparks fly in the hit's colour,
## a melee hit stops the game for MELEE_STOP and a heavy one shakes the camera. Hits from the
## enemy side do nothing here.
static func hero_hit(target: Node, info: HitInfo, at: Vector3) -> void:
	if info == null or info.team != "hero" or target == null or not is_instance_valid(target):
		return
	if not target.is_inside_tree():
		return
	flash_white(target)
	var lv := target.get_tree().get_first_node_in_group("level") as Level
	if lv == null:
		return
	var w := clampi(info.weight, 0, 2)
	lv.sparks(at, spark_colour(info))
	lv.impact(at, spark_colour(info), 0.8 + 0.45 * w)
	Audio.sfx_at("hit_shot" if info.source == "shot" or info.source == "card" else HIT_SOUNDS[w], at, 1.0, 2.0)
	if info.sound != "":
		Audio.sfx_at(info.sound, at)
	if w > 0:
		Audio.duck(3.0 * w, 0.35)
	if info.source == "melee":
		var dead := target.has_method("is_alive") and not bool(target.call("is_alive"))
		lv.hit_stop(float(STOPS[w]) + (KILL_STOP if dead else 0.0))
		lv.shake(float(SHAKES[w]))
	elif info.heavy:
		lv.shake(HEAVY_SHAKE)


## Where sparks fly for a hit on `target`: its lock point when it has one, else `fallback`.
static func hit_point(target: Node, fallback: Vector3) -> Vector3:
	if target != null and is_instance_valid(target) and target.has_method("lock_point"):
		var p: Variant = target.call("lock_point")
		if p is Vector3:
			return p
	return fallback


## Every mesh under `n` draws white for one rendered frame (a material overlay, so it never
## fights the wind-up flash, the screech red or the wisp's looks, which use material_override).
static func flash_white(n: Node) -> void:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var meshes: Array[GeometryInstance3D] = []
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := c as MeshInstance3D
		if m == null or NO_FLASH.has(str(m.name)) or not m.is_visible_in_tree():
			continue
		meshes.append(m)
	if n is MeshInstance3D:
		meshes.append(n as MeshInstance3D)
	if meshes.is_empty():
		return
	var white := _white_material()
	for g in meshes:
		g.material_overlay = white
	var clear := func() -> void:
		for g2 in meshes:
			if is_instance_valid(g2) and g2.material_overlay == white:
				g2.material_overlay = null
	# Cleared once a frame has been drawn; the timer covers headless runs that draw nothing.
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(clear, CONNECT_ONE_SHOT)
	# The timer also unhooks the draw callback: in headless runs no frame is drawn, and a
	# callback left on the RenderingServer holds the material until it shuts down (crash at exit), so
	# those never hook it.
	var fallback := func() -> void:
		clear.call()
		if RenderingServer.frame_post_draw.is_connected(clear):
			RenderingServer.frame_post_draw.disconnect(clear)
	n.get_tree().create_timer(0.1, true, false, true).timeout.connect(fallback)


static var _white: StandardMaterial3D = null


static func _white_material() -> StandardMaterial3D:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_white.albedo_color = Color.WHITE
	return _white
