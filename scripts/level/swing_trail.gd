class_name SwingTrail
extends MeshInstance3D
## The ribbon a swing leaves in the air: the strip swept by two points (a stick's grip and tip, a
## shin and foot) over the last LIFE seconds, bright at the leading edge and fading behind.

const LIFE := 0.13
const SMOOTH := 3  ## extra slices between two frames, along a curve

var _a: Node3D = null
var _b: Node3D = null
var _a_at := Vector3.ZERO
var _b_at := Vector3.ZERO
var _left := 0.0
var _delay := 0.0
var _colour := Color.WHITE
## [grip, tip, age]
var _points: Array = []
var _im := ImmediateMesh.new()


func _init() -> void:
	name = "SwingTrail"
	top_level = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	material_override = _shared()
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)


static var _mat: StandardMaterial3D = null


## One material for every trail, kept so its shader is only ever compiled once.
static func _shared() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	m.no_depth_test = false
	_mat = m
	return m


## Follows `a` (offset `a_at`) and `b` (`b_at`) for `seconds`, after `delay`.
func start(a: Node3D, a_at: Vector3, b: Node3D, b_at: Vector3, seconds: float, colour: Color, delay := 0.0) -> void:
	_a = a
	_a_at = a_at
	_b = b
	_b_at = b_at
	_left = seconds
	_delay = delay
	_colour = colour
	_points.clear()


## A still ribbon a few millimetres long at `at` (Feedback.warm_up).
func show_speck(at: Vector3) -> void:
	_points = [[at, at + Vector3.UP * 0.004, 0.0], [at + Vector3.RIGHT * 0.004, at + Vector3(0.004, 0.004, 0), 0.0]]
	_draw_strip()
	set_process(false)


func stop() -> void:
	_left = 0.0


func is_live() -> bool:
	return _left > 0.0 or not _points.is_empty()


func _process(delta: float) -> void:
	if not is_live():
		return
	for p in _points:
		p[2] += delta
	while not _points.is_empty() and _points[0][2] > LIFE:
		_points.pop_front()
	if _left > 0.0:
		if _delay > 0.0:
			_delay -= delta
		elif is_instance_valid(_a) and is_instance_valid(_b) and _a.is_inside_tree() and _b.is_inside_tree():
			_left -= delta
			_points.append([_a.get_global_transform_interpolated() * _a_at,
					_b.get_global_transform_interpolated() * _b_at, 0.0])
		else:
			_left = 0.0
	_draw_strip()


func _draw_strip() -> void:
	_im.clear_surfaces()
	var n := _points.size()
	if n < 2:
		return
	global_transform = Transform3D.IDENTITY
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n - 1:
		var p0: Array = _points[maxi(i - 1, 0)]
		var p1: Array = _points[i]
		var p2: Array = _points[i + 1]
		var p3: Array = _points[mini(i + 2, n - 1)]
		for k in SMOOTH + 1:
			_slice(p0, p1, p2, p3, float(k) / float(SMOOTH + 1))
	_slice(_points[n - 1], _points[n - 1], _points[n - 1], _points[n - 1], 0.0)
	_im.surface_end()


func _slice(p0: Array, p1: Array, p2: Array, p3: Array, t: float) -> void:
	var f := clampf(1.0 - lerpf(p1[2], p2[2], t) / LIFE, 0.0, 1.0)
	_im.surface_set_color(Color(_colour, 0.0))
	_im.surface_add_vertex((p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], t))
	_im.surface_set_color(Color(_colour.lerp(Color.WHITE, f * 0.6), _colour.a * f * f))
	_im.surface_add_vertex((p1[1] as Vector3).cubic_interpolate(p2[1], p0[1], p3[1], t))
