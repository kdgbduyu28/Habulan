class_name LakeWave
extends Node3D
## A crest that rises at the lake's edge, waits, then crosses the whole arena. It has two gaps, and a
## strip of light on the ground shows where each will pass; a dodge goes through it and a guard
## holds it.

const SPEED := 9.0
const GAP := 3.4
const HEIGHT := 1.5
const THICK := 0.7

var radius := 11.0
var wait := 1.6
var damage_q := 3
var attacker: Object = null
var gaps: Array[float] = []

var _t := 0.0
var _hit := false
var _going := false
var _crest: Node3D = null
var _lanes: Node3D = null


## `dir` is the way it travels; it starts at the rim behind `centre`.
static func rise(parent: Node, centre: Vector3, dir: Vector3, p_radius: float, p_wait: float, p_gaps: Array[float], q: int, by: Object) -> LakeWave:
	var w := LakeWave.new()
	w.radius = p_radius
	w.wait = p_wait
	w.gaps = p_gaps
	w.damage_q = q
	w.attacker = by
	parent.add_child(w)
	w.global_position = centre
	w.rotation.y = atan2(-dir.x, -dir.z)
	return w


func _ready() -> void:
	add_to_group("lake_wave")
	var pen := MeshPen.new()
	var x := -radius
	while x < radius:
		if not in_gap(x + 0.5):
			var h := HEIGHT + 0.16 * sin(x * 2.3)
			pen.box(Vector3(x + 0.5, h * 0.5, 0.1), Vector3(1.02, h, THICK), Color("#4f9fc0"))
			pen.box(Vector3(x + 0.5, h * 0.75, -0.3), Vector3(1.02, h * 0.5, 0.4), Color("#7fc8dc"), Basis(Vector3.RIGHT, 0.35))
			pen.box(Vector3(x + 0.5, h + 0.08, -0.28), Vector3(1.04, 0.24, 0.62), Color("#f4fdff"))
		x += 1.0
	_crest = Node3D.new()
	add_child(_crest)
	Flood._mesh(_crest, pen, Flora.material(Color.WHITE, 0.5))
	_crest.position.z = radius
	_crest.scale.y = 0.05
	_lanes = Node3D.new()
	add_child(_lanes)
	for g in gaps:
		var strip := LevelBuilder.box_mesh(Vector3(GAP - 0.4, 0.02, radius * 2.0), Vector3(g, 0.08, 0), Color.WHITE)
		strip.material_override = Flood._flat(Color("#ffe9a0"), 0.34)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lanes.add_child(strip)
	Audio.sfx_at("wave_rise", global_position, 1.0, 4.0)


func in_gap(x: float) -> bool:
	return gaps.any(func(g: float) -> bool: return absf(x - g) < GAP * 0.5)


func catches(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) <= radius and absf(l.z - _crest.position.z) < THICK and l.y < HEIGHT and l.y > -1.0 and not in_gap(l.x)


func _physics_process(delta: float) -> void:
	_t += delta
	_crest.scale.y = clampf(_t / (wait * 0.8), 0.05, 1.0)
	if _t < wait:
		return
	if not _going:
		_going = true
		Audio.sfx_at("wave_break", global_position, 1.0, 5.0)
	_crest.position.z -= SPEED * delta
	var hero := Hero.current(get_tree())
	if not _hit and hero != null and catches(hero.global_position):
		_hit = true
		var info := HitInfo.new()
		info.source = "wave"
		info.damage_q = damage_q
		info.damage = 0
		info.knock = -global_basis.z * 5.0
		info.from_pos = hero.global_position + global_basis.z * 1.5
		info.attacker = attacker if is_instance_valid(attacker) else null
		hero.take_hit(info)
	if _crest.position.z < -radius:
		queue_free()
