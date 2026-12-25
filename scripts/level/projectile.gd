class_name Projectile
extends Node3D
## Straight shot shared by Nene's slingshot, Teks's cards and spark, and the wisp's orb.
## Each physics step it moves `speed * delta` along `dir`. It first raycasts the step on the
## world layer and is clipped where it meets a wall, so nothing behind world geometry is ever
## hit. It then sweeps a `radius` sphere over the (clipped) step for Hurtboxes of the other team
## and hits the first owner with `take_hit`, once. It is spent (signal, then freed) on its first
## hit, on a wall, or after `max_range` metres.

signal spent(at: Vector3)

const MASK_WORLD := 1

var info: HitInfo = null
var dir := Vector3.FORWARD
var speed := 20.0
var max_range := 16.0
var radius := 0.2
var team := "hero"
var hits_world := true
## Shared by every shot of one volley (Teks's card fan): owners already in it are skipped, and
## each owner this shot hits is added, so a target takes at most one shot per volley.
var shared_hit: Dictionary = {}

## How many enemies it goes through before one stops it.
var pierce := 0
## Whom the last hit landed on (null for a wall or the end of its range).
var last_hit: Node = null

var _travelled := 0.0
var _done := false
var _shape := SphereShape3D.new()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON


## Adds the caller's mesh as the visible part of the shot.
func add_visual(mesh: Node3D) -> void:
	if mesh != null:
		add_child(mesh)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if info == null or not is_inside_tree():
		_finish(global_position)
		return
	var d := dir.normalized() if dir.length() > 0.0001 else Vector3.FORWARD
	var step := speed * delta
	var last := false
	if _travelled + step >= max_range:
		step = maxf(0.0, max_range - _travelled)
		last = true
	var from := global_position
	var to := from + d * step
	var wall := false
	if hits_world and step > 0.0:
		var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD)
		q.collide_with_areas = false
		q.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			# A zero normal means the shot started inside the wall: stop where it is.
			to = from if (hit.normal as Vector3) == Vector3.ZERO else hit.position
			wall = true
	if _sweep(from, to, d):
		return
	global_position = to
	_travelled += from.distance_to(to)
	if wall or last:
		_finish(to)


## Samples the segment no more than `radius` apart so fast shots can't skip a hurtbox.
## Returns true when it hit something (the projectile is then spent).
func _sweep(from: Vector3, to: Vector3, d: Vector3) -> bool:
	_shape.radius = radius
	var length := from.distance_to(to)
	var samples := maxi(1, ceili(length / maxf(radius, 0.05)))
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.collision_mask = Hurtbox.LAYER_ENEMY_HIT if team == "hero" else Hurtbox.LAYER_HERO_HIT
	q.collide_with_areas = true
	q.collide_with_bodies = false
	for i in samples:
		var at := from.lerp(to, float(i + 1) / float(samples))
		q.transform = Transform3D(Basis.IDENTITY, at)
		for r in space.intersect_shape(q, 8):
			var hb := r.get("collider") as Hurtbox
			if hb == null or hb.owner_node == null or not is_instance_valid(hb.owner_node):
				continue
			if not hb.owner_node.has_method("take_hit"):
				continue
			if shared_hit.has(hb.owner_node):
				continue
			shared_hit[hb.owner_node] = true
			var i_hit := info.duplicate_info()
			i_hit.from_pos = at
			i_hit.knock = d * 3.0
			var who := hb.owner_node
			if pierce > 0:
				pierce -= 1
				who.take_hit(i_hit)
				Feedback.hero_hit(who, i_hit, at)
				continue
			global_position = at
			_done = true
			last_hit = who
			who.take_hit(i_hit)
			Feedback.hero_hit(who, i_hit, at)
			_finish(at)
			return true
	return false


func _finish(at: Vector3) -> void:
	_done = true
	set_physics_process(false)
	spent.emit(at)
	queue_free()
