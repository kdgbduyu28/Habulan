class_name GroundMark
extends Node3D
## A circle on the floor that fills with pale light and then bursts upward: stand outside it.

const BURST := 0.35

var reach := 1.8
var wait := 1.2
var damage_q := 2
var attacker: Object = null

var _t := 0.0
var _hit := false
var _fill: MeshInstance3D = null
var _column: MeshInstance3D = null


static func disc() -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 24
	cm.rings = 1
	return cm


static func drop(parent: Node, at: Vector3, p_reach: float, p_wait: float, q: int, by: Object) -> GroundMark:
	var g := GroundMark.new()
	g.reach = p_reach
	g.wait = p_wait
	g.damage_q = q
	g.attacker = by
	parent.add_child(g)
	g.global_position = at
	return g


func _ready() -> void:
	add_to_group("ground_mark")
	var c := Color("#c9b0ff")
	var rim := EchoBellPost._glow_mesh(EchoBellPost._torus(), c)
	rim.visible = true
	rim.position.y = 0.1
	rim.scale = Vector3(reach, 1.0, reach)
	add_child(rim)
	_fill = EchoBellPost._glow_mesh(disc(), c)
	_fill.material_override = Flood._flat(c, 0.45)
	_fill.visible = true
	_fill.position.y = 0.08
	add_child(_fill)
	_column = EchoBellPost._glow_mesh(disc(), c)
	_column.material_override = Flood._flat(Color("#efe6ff"), 0.6)
	add_child(_column)


func _physics_process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / wait, 0.02, 1.0)
	_fill.scale = Vector3(reach * k, 1.0, reach * k)
	if _t < wait:
		return
	if not _column.visible:
		_column.visible = true
		Audio.sfx_at("spirit_burst", global_position, 1.0, 2.0)
	var h := maxf(1.0, 90.0 * sin(clampf((_t - wait) / BURST, 0.0, 1.0) * PI))
	_column.scale = Vector3(reach * 0.9, h, reach * 0.9)
	_column.position.y = h * 0.01
	var hero := Hero.current(get_tree())
	if not _hit and hero != null:
		var d := hero.global_position - global_position
		if absf(d.y) < 1.5 and Vector2(d.x, d.z).length() < reach:
			_hit = true
			var info := HitInfo.new()
			info.damage_q = damage_q
			info.damage = 0
			info.from_pos = global_position
			info.knock = d.normalized() * 4.0
			info.attacker = attacker if is_instance_valid(attacker) else null
			hero.take_hit(info)
	if _t >= wait + BURST:
		queue_free()
