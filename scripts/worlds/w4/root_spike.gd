class_name RootSpike
extends Node3D
## A crack in the ground that a root comes up through once rise() is called. Until then it only
## warns. It hurts the hero once as it comes up, then sinks away.

const RADIUS := 0.8
const UP_TIME := 0.18
const HOLD := 0.7

static var _root_mesh: ArrayMesh = null
static var _crack_mesh: ArrayMesh = null

var damage_q := 2
var attacker: Object = null

var _wait := -1.0
var _t := 0.0
var _hit := false
var _root: MeshInstance3D = null


func _ready() -> void:
	add_to_group("root_spike")
	if _root_mesh == null:
		var pen := MeshPen.new()
		for i in 4:
			var a := TAU * float(i) / 4.0
			var d := Vector3(cos(a), 0, sin(a))
			pen.tube([d * 0.5 - Vector3.UP * 0.3, d * 0.32 + Vector3.UP * 0.7, d * 0.05 + Vector3.UP * (1.5 + 0.2 * float(i % 2))], 0.17, 0.02, 5,
					WoodLook.BARK_PALE if i % 2 else WoodLook.BARK)
		_root_mesh = pen.commit(Flora.material(Color.WHITE, 0.12))
		var c := MeshPen.new()
		for i in 5:
			c.box(Vector3(0, 0.05, 0), Vector3(0.1, 0.03, 1.3 - 0.12 * float(i)), Color("#ffb04a"), Basis(Vector3.UP, 0.63 * float(i)))
		_crack_mesh = c.commit(Flora.material(Color.WHITE, 0.9))
	var crack := MeshInstance3D.new()
	crack.mesh = _crack_mesh
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crack)
	_root = MeshInstance3D.new()
	_root.mesh = _root_mesh
	_root.visible = false
	add_child(_root)


func rise(delay: float) -> void:
	_wait = delay


func is_up() -> bool:
	return _root.visible


func _physics_process(delta: float) -> void:
	if _wait < 0.0:
		return
	_t += delta
	var t := _t - _wait
	if t < 0.0:
		return
	if not _root.visible:
		_root.visible = true
		Audio.sfx_at("root_grow", global_position, 1.6, -4.0)
	_root.scale = Vector3(1.0, maxf(0.05, minf(t / UP_TIME, 1.0) * (1.0 - smoothstep(HOLD, HOLD + 0.3, t))), 1.0)
	if t > HOLD + 0.3:
		queue_free()
		return
	var hero := Hero.current(get_tree())
	if _hit or hero == null or t > UP_TIME + 0.15:
		return
	var d := hero.global_position - global_position
	if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < RADIUS:
		_hit = true
		var info := HitInfo.new()
		info.damage_q = damage_q
		info.damage = 0
		info.from_pos = global_position
		info.unblockable = true
		info.attacker = attacker if is_instance_valid(attacker) else null
		hero.take_hit(info)
