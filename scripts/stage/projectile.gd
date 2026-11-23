class_name Projectile
extends Area2D
## One shot, either team. Hero shots (physics layer 4) detect enemies (layer 3) + world (1);
## enemy shots (layer 5) detect the hero (layer 2) + world.
##
## Spec keys (all optional): damage:int, speed, gravity, lifetime, pierce (extra targets it
## passes through; -1 = infinite), homing (rad/s), bounce (bool: bounces off ground),
## bounce_v (upward speed after a bounce, default 600), rehit (per-target re-hit cooldown s;
## when > 0 the shot never spends pierce and keeps hitting), radius, tag_bonus {tag: mult},
## texture_id, follow_camera (bool: bounces off the visible left/right edges), spin (rad/s).
## Targets are anything with `hit(amount, tag_bonus)` (enemies must also be in group "enemy"
## for homing). Enemy shots call hero.take_hit(damage, x).

const ENEMY_GROUP := "enemy"
const FX_DIR := "res://assets/sprites/fx/"

var team := "hero"
var damage := 1
var speed := 600.0
var fall_gravity := 0.0
var lifetime := 1.0
var pierce := 0
var homing := 0.0
var bounce := false
var bounce_v := 600.0
var rehit := 0.0
var radius := 10.0
var tag_bonus := {}
var texture_id := ""
var follow_camera := false
var spin := 0.0
var velocity := Vector2.ZERO

var _age := 0.0
var _hits_left := 1
var _hit_times := {}
var _target: Node2D
var _retarget := 0.0
var _tex: Texture2D
var _dead := false


static func spawn(parent: Node, at: Vector2, dir: Vector2, spec: Dictionary, p_team: String) -> Projectile:
	var p := Projectile.new()
	p.team = p_team
	p.damage = int(spec.get("damage", 1))
	p.speed = float(spec.get("speed", 600.0))
	p.fall_gravity = float(spec.get("gravity", 0.0))
	p.lifetime = float(spec.get("lifetime", 1.0))
	p.pierce = int(spec.get("pierce", 0))
	p.homing = float(spec.get("homing", 0.0))
	p.bounce = bool(spec.get("bounce", false))
	p.bounce_v = float(spec.get("bounce_v", 600.0))
	p.rehit = float(spec.get("rehit", 0.0))
	p.radius = float(spec.get("radius", 10.0))
	p.tag_bonus = spec.get("tag_bonus", {})
	p.texture_id = str(spec.get("texture_id", ""))
	p.follow_camera = bool(spec.get("follow_camera", false))
	p.spin = float(spec.get("spin", 0.0))
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	p.velocity = d * p.speed
	p._hits_left = 999999 if p.pierce < 0 else p.pierce + 1
	parent.add_child(p)
	p.global_position = at
	if p.spin == 0.0 and p.texture_id in ["tsinelas", "garlic", "card"]:
		p.rotation = d.angle()
	return p


func _ready() -> void:
	collision_layer = (1 << 3) if team == "hero" else (1 << 4)
	collision_mask = ((1 << 2) if team == "hero" else (1 << 1)) | (1 << 0)
	monitorable = true
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	cs.shape = shape
	add_child(cs)
	var path := FX_DIR + texture_id + ".png"
	if texture_id != "" and ResourceLoader.exists(path):
		_tex = load(path) as Texture2D
	z_index = 2
	body_entered.connect(_touch)
	area_entered.connect(_touch)


## A shield / spinning top destroyed this shot.
func blocked() -> void:
	_die()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	if _age >= lifetime:
		_die()
		return
	if homing > 0.0:
		_steer(delta)
	velocity.y += fall_gravity * delta
	global_position += velocity * delta
	if spin != 0.0:
		rotation += spin * delta
	if follow_camera:
		_bounce_off_view()
	if global_position.y > StageLayout.KILL_PLANE_Y + 100.0:
		_die()
	if rehit > 0.0:
		_rehit_overlaps()
	queue_redraw()


func _draw() -> void:
	if _tex != null:
		var s := _tex.get_size()
		var k := radius * 2.4 / maxf(s.x, s.y)
		draw_texture_rect(_tex, Rect2(-s * k * 0.5, s * k), false)
	else:
		PlaceholderArt.draw_projectile(self, texture_id, radius)


func _die() -> void:
	if _dead:
		return
	_dead = true
	queue_free()


func _touch(n: Node) -> void:
	if _dead:
		return
	var pb := n as PhysicsBody2D
	if pb != null and (pb.collision_layer & 1) != 0 and not n.has_method("hit"):
		_hit_world(n)
		return
	if team == "hero":
		if n.has_method("hit"):
			_hit_target(n)
	elif n.has_method("take_hit"):
		n.take_hit(damage, global_position.x)
		_die()


func _hit_world(n: Node) -> void:
	if n.is_in_group("one_way") and not (bounce and velocity.y > 0.0):
		return  # shots fly through one-way platforms (tops bounce on them from above)
	if bounce and velocity.y > 0.0:
		velocity.y = -bounce_v
		return
	if bounce and rehit > 0.0:
		return
	_die()


func _hit_target(n: Node) -> void:
	var id := n.get_instance_id()
	var now := float(_age)
	if rehit > 0.0:
		if now < float(_hit_times.get(id, -1e9)) + rehit:
			return
		_hit_times[id] = now
		n.hit(damage, tag_bonus)
		return
	if _hit_times.has(id):
		return
	_hit_times[id] = now
	n.hit(damage, tag_bonus)
	_hits_left -= 1
	if _hits_left <= 0:
		_die()


## Overlap checks only fire on entry, so re-hit shots poll what they currently touch.
func _rehit_overlaps() -> void:
	if team != "hero":
		return
	for n in get_overlapping_bodies():
		if n.has_method("hit"):
			_hit_target(n)
	for n in get_overlapping_areas():
		if n.has_method("hit"):
			_hit_target(n)


func _steer(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0 or _target == null or not is_instance_valid(_target):
		_retarget = 0.1
		_target = _find_target()
	if _target == null:
		return
	var want := (_target.global_position - global_position).angle()
	var cur := velocity.angle()
	var diff := wrapf(want - cur, -PI, PI)
	var step := clampf(diff, -homing * delta, homing * delta)
	velocity = velocity.rotated(step)


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_d := 800.0 * 800.0
	var fwd := velocity.normalized()
	for n in get_tree().get_nodes_in_group(ENEMY_GROUP):
		var e := n as Node2D
		if e == null or not e.is_inside_tree():
			continue
		var off := e.global_position - global_position
		if off.normalized().dot(fwd) < 0.3:
			continue
		var d := off.length_squared()
		if d < best_d:
			best_d = d
			best = e
	return best


func _bounce_off_view() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var half := get_viewport_rect().size.x * 0.5
	var lo := cam.global_position.x - half + radius
	var hi := cam.global_position.x + half - radius
	if global_position.x < lo:
		global_position.x = lo
		velocity.x = absf(velocity.x)
	elif global_position.x > hi:
		global_position.x = hi
		velocity.x = -absf(velocity.x)
