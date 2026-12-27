class_name ShockRing
extends Node3D
## A shockwave running out along the floor. It hurts the hero once if it meets them on the
## ground; a dodge rolls through it, also after its first, untouchable part.

const SPEED := 8.5
const BAND := 0.45
const LOW := 0.7  ## m over the floor it still catches

var reach := 7.0
var damage_q := 3
var attacker: Object = null

var _r := 0.4
var _hit := false
var _mesh: MeshInstance3D = null


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	_mesh.mesh = tm
	_mesh.material_override = Toon.material(Color("#ffb347"), false, Color("#ffb347"))
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.position.y = 0.12
	_mesh.scale = Vector3(_r, 1.0, _r)
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_r += SPEED * delta
	_mesh.scale = Vector3(_r, 1.0 + _r * 0.3, _r)
	if _r >= reach:
		queue_free()
	var hero := Hero.current(get_tree())
	if not _hit and hero != null and touches(hero.global_position):
		_hit = true
		if hero.state == Hero.State.DODGE:
			return  # the whole roll counts: one away from it is caught up in its last moment
		var info := HitInfo.new()
		info.source = "ring"
		info.damage_q = damage_q
		info.damage = 0
		info.from_pos = global_position
		info.knock = (hero.global_position - global_position).normalized() * 5.0
		info.unblockable = true
		info.attacker = attacker if is_instance_valid(attacker) else null
		hero.take_hit(info)


func touches(p: Vector3) -> bool:
	var d := p - global_position
	return absf(d.y) < LOW and absf(Vector2(d.x, d.z).length() - _r) < BAND
