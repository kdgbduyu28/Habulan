class_name SafeCircle
extends Node3D
## The King's last trick: the floor's light draws in to a circle. Outside `radius` the dark
## bites every BITE seconds.

const BITE := 1.1
const DAMAGE_Q := 1
const CLOSE_TIME := 3.0
const SIDES := 48

var radius := 14.0
var outer := 14.0
var goal := 7.5

var _bite := BITE
var _speed := 1.0
var _dark: MeshInstance3D = null
var _rim: MeshInstance3D = null


func setup(p_outer: float, p_goal: float) -> void:
	outer = p_outer
	radius = p_outer
	goal = p_goal
	_speed = (outer - goal) / CLOSE_TIME


func _ready() -> void:
	_dark = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.13, 0.02, 0.2, 0.72)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dark.material_override = mat
	_dark.position.y = 0.09
	_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dark)
	_rim = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.985
	tm.outer_radius = 1.0
	tm.rings = SIDES
	tm.ring_segments = 4
	_rim.mesh = tm
	_rim.material_override = Toon.material(Color("#b98cff"), false, Color("#b98cff"))
	_rim.position.y = 0.12
	add_child(_rim)
	_draw_dark()


func outside(p: Vector3) -> bool:
	var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	return d > radius and d < outer  # beyond the arena (the way back in) is safe


func _physics_process(delta: float) -> void:
	if radius > goal:
		radius = maxf(goal, radius - _speed * delta)
		_draw_dark()
	var hero := Hero.current(get_tree())
	if hero == null or not outside(hero.global_position):
		_bite = BITE
		return
	_bite -= delta
	if _bite <= 0.0:
		_bite = BITE
		hero.take_damage(DAMAGE_Q, hero.global_position)


func _draw_dark() -> void:
	_rim.scale = Vector3(radius, 1.0, radius)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SIDES + 1:
		var a := TAU * float(i) / float(SIDES)
		var d := Vector3(cos(a), 0.0, sin(a))
		st.add_vertex(d * radius)
		st.add_vertex(d * (outer + 1.0))
	_dark.mesh = st.commit()
