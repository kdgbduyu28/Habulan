class_name WindZone
extends Node3D
## Wind over some cells (marker `wind`: `cells`, `dir`, `speed` m/s, `on`/`off` seconds, `delay`).
## `off` 0 blows without a break. It pushes the hero on the ground and in the air; anything solid
## close upwind (a rock, a wall, a block) gives shelter. Each gust shows its streaks for TELL
## seconds before it bites.

const TELL := 0.7
const FADE := 0.35
const SHELTER := 2.8
const HEIGHT := 7.0
const DIRS := {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}
const PER_CELL := 2
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float strength = 1.0;
uniform float speed = 8.0;
uniform vec4 tint : source_color = vec4(0.95, 0.98, 1.0, 0.5);
varying float fade;
void vertex() {
	float h = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float t = fract(TIME * speed / 9.0 * (0.8 + 0.4 * h) + h);
	VERTEX.z += (0.5 - t) * 7.0;
	VERTEX.y += sin(t * 6.2831 + h * 9.0) * 0.18;
	fade = sin(t * 3.14159);
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * fade * strength * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.65, UV.y);
}
"""

static var _shader: Shader = null

var marker_id := ""
var dir := Vector3.FORWARD
var speed := 3.0
var on_time := 0.0
var off_time := 0.0
## Off until something starts it (the Tikbalang's howl).
var dormant := false

var _cells: Dictionary = {}
var _size := 2.0
var _t := 0.0
var _mat: ShaderMaterial = null
var _streaks: MultiMeshInstance3D = null
var _was := 0.0


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	_size = l.cell
	dir = DIRS.get(str(m.get("dir", "n")), Vector3.FORWARD)
	speed = float(m.get("speed", 3.0))
	on_time = float(m.get("on", 2.4))
	off_time = float(m.get("off", 0.0))
	_t = float(m.get("delay", 0.0))
	dormant = bool(m.get("dormant", false))
	add_to_group("wind")
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("speed", 6.0 + speed * 1.6)
	_mat.set_shader_parameter("strength", 0.0)
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.05, 2.6)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	var cells := LayoutValidator.marker_cells(m)
	mm.instance_count = cells.size() * PER_CELL
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	var i := 0
	for c in cells:
		var y := float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))
		_cells[c] = y
		for k in PER_CELL:
			var at := l.world_pos(c.x, c.y, y) - pos + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.3, 3.2), rng.randf_range(-0.9, 0.9))
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
			i += 1
	_streaks = MultiMeshInstance3D.new()
	_streaks.multimesh = mm
	_streaks.material_override = _mat
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streaks)
	_aim()


## Turns the streaks to blow along `dir` (each keeps its own place).
func _aim() -> void:
	var b := Basis(Vector3.UP, atan2(-dir.x, -dir.z))
	var mm := _streaks.multimesh
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(b, mm.get_instance_transform(i).origin))


## How hard it blows (0..1) `t` seconds in. A gust: `off` calm, whose last TELL seconds only show, then `on`.
static func strength_at(t: float, on_s: float, off_s: float) -> float:
	if off_s <= 0.0:
		return 1.0
	var p := fposmod(t, on_s + off_s)
	if p < off_s:
		return 0.0
	p -= off_s
	return clampf(minf(p, on_s - p) / FADE, 0.0, 1.0)


## 0..1: how visible it is, which starts TELL seconds before the push.
static func shown_at(t: float, on_s: float, off_s: float) -> float:
	if off_s <= 0.0:
		return 0.75
	var s := strength_at(t, on_s, off_s)
	return maxf(s, 0.4 if strength_at(t + TELL, on_s, off_s) > 0.0 else 0.0)


func strength() -> float:
	return 0.0 if dormant else strength_at(_t, on_time, off_time)


func reverse() -> void:
	dir = -dir
	dormant = false
	_aim()


func holds(p: Vector3) -> bool:
	var c := Vector2i(floori(p.x / _size), floori(p.z / _size))
	return _cells.has(c) and p.y > float(_cells[c]) - 0.5 and p.y < float(_cells[c]) + HEIGHT


func _physics_process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter("strength", 0.0 if dormant else shown_at(_t, on_time, off_time))
	var s := strength()
	var hero := Hero.current(get_tree())
	var near := hero != null and holds(hero.global_position)
	if near and s > 0.0 and _was <= 0.0 and off_time > 0.0:
		Audio.sfx("gust_blow", randf_range(0.9, 1.1), -3.0)
	_was = s
	if near and s > 0.0 and not sheltered(hero):
		hero.wind += dir * speed * s


## Something solid stands close upwind of the hero.
func sheltered(hero: Hero) -> bool:
	var from := hero.global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from - dir * SHELTER, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
