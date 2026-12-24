class_name VoidArcher
extends Wisp
## Void archer (brain "archer"): a hooded shade that keeps its distance. A thin line shows where it
## is aiming; the line follows the hero, then stops and brightens for LOCK seconds, and the arrow
## goes exactly there. Step off the line. Out of arrows it sinks and rests.

const LOCK := 0.4
const ARROW_RANGE := 20.0
const LINE := Color("#ff6adf")

var _aim_dir := Vector3.FORWARD
var _line: MeshInstance3D = null
var _line_mat: StandardMaterial3D = null


func _ready() -> void:
	super._ready()
	_line = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 1.0)
	_line.mesh = bm
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.albedo_color = Color(LINE, 0.4)
	_line.material_override = _line_mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	_line.visible = false
	add_child(_line)


## Taller than a wisp; hung so its hood is where the shots come from.
func _figure_height() -> float:
	return 1.5


func _build_figure() -> void:
	super._build_figure()
	_figure.position.y = -0.75


func is_locked() -> bool:
	return _state == "windup" and _state_time >= windup_time() - LOCK


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as ArcherLook
	if lk != null:
		lk.drawn = next == "windup"
	if next == "cast" and _line != null:
		Audio.sfx_at("arrow", global_position, randf_range(0.95, 1.05), 2.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _line == null:
		return
	_line.visible = _alive and _state == "windup"
	if not _line.visible:
		return
	var from := lock_point()
	if not is_locked() and target != null and is_instance_valid(target):
		_aim_dir = (target.global_position + Vector3(0, 0.8, 0) - from).normalized()
	elif is_locked():
		_line_mat.albedo_color = Color(LINE.lightened(0.5), 0.95)
	if not is_locked():
		_line_mat.albedo_color = Color(LINE, 0.4)
	var to := from + _aim_dir * ARROW_RANGE
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD))
	if not hit.is_empty():
		to = hit.position
	var length := maxf(0.1, from.distance_to(to))
	var up := Vector3.UP if absf(_aim_dir.y) < 0.98 else Vector3.RIGHT
	_line.global_transform = Transform3D(Basis.looking_at(_aim_dir, up).scaled_local(Vector3(1.0 if not is_locked() else 2.2, 1.0, length)), (from + to) * 0.5)


func _cast_orb() -> void:
	super._cast_orb()
	if last_orb == null or not is_instance_valid(last_orb):
		return
	last_orb.dir = _aim_dir
	last_orb.radius = 0.2
	last_orb.max_range = ARROW_RANGE
	for c in last_orb.get_children():
		c.queue_free()
	var pen := MeshPen.new()
	pen.tube([Vector3(0, 0, 0.7), Vector3(0, 0, -0.5)], 0.035, 0.035, 5, Color("#4a1f66"), 0.6, 0.6)
	pen.tube([Vector3(0, 0, -0.45), Vector3(0, 0, -0.85)], 0.12, 0.0, 5, LINE, 1.0, 1.0)
	for i in 3:
		var a := TAU * float(i) / 3.0
		pen.tube([Vector3(cos(a) * 0.12, sin(a) * 0.12, 0.8), Vector3(0, 0, 0.45)], 0.05, 0.02, 3, LINE, 0.8, 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 1.0))
	last_orb.add_visual(mi)
	var up := Vector3.UP if absf(_aim_dir.y) < 0.98 else Vector3.RIGHT
	last_orb.basis = Basis.looking_at(_aim_dir, up)
