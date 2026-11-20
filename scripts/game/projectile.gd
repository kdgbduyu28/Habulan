class_name Projectile
extends Node3D
## A hero bolt/spell. Moves straight, hits enemies it passes (checked by distance, no
## physics bodies needed for ~20 enemies), stops at walls.

const HIT_RADIUS := 0.6

var dir := Vector3.FORWARD
var speed := 18.0
var mult := 1.0
var hero: Hero
var pierce := 0
var max_range := 10.0
var _travelled := 0.0
var _hit: Array = []


static func fire(parent: Node, from: Vector3, p_dir: Vector3, p_speed: float, p_mult: float,
		p_hero: Hero, p_pierce: int, p_range: float, color: Color) -> Projectile:
	var p := Projectile.new()
	p.dir = p_dir.normalized()
	p.speed = p_speed
	p.mult = p_mult
	p.hero = p_hero
	p.pierce = p_pierce
	p.max_range = p_range
	p.position = from
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.09
	cap.height = 0.7
	cap.radial_segments = 6
	cap.rings = 2
	mi.mesh = cap
	mi.rotation_degrees.x = 90.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	parent.add_child(p)
	if p.dir.length() > 0.0:
		p.look_at(p.global_position + p.dir, Vector3.UP)
	return p


func _physics_process(delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	var step := dir * speed * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step, 1)
	var wall := space.intersect_ray(q)
	global_position += step
	_travelled += step.length()
	for e in hero.enemies_within(global_position, HIT_RADIUS):
		if e in _hit:
			continue
		_hit.append(e)
		hero.deal(e, mult)
		pierce -= 1
		if pierce < 0:
			queue_free()
			return
	if not wall.is_empty() or _travelled >= max_range:
		queue_free()
