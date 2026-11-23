class_name Shockwave
extends Area2D
## The queen's Shriek: a low wave hugging the ground that travels one way (dir) at speed px/s.
## Damages the hero once on contact; it is ~HEIGHT tall, so a jump clears it. Freed once it
## leaves [min_x, max_x].

const HEIGHT := 40.0
const WIDTH := 44.0

var dir := 1
var speed := 420.0
var damage := 10.0
var min_x := -INF
var max_x := INF

var _hit := false


## Spawns one wave with its base on `ground_y` at `x`.
static func spawn(parent: Node, x: float, ground_y: float, p_dir: int, p_damage: float,
		p_speed: float, p_min_x: float, p_max_x: float) -> Shockwave:
	var w := Shockwave.new()
	w.dir = p_dir
	w.damage = p_damage
	w.speed = p_speed
	w.min_x = p_min_x
	w.max_x = p_max_x
	parent.add_child(w)
	w.global_position = Vector2(x, ground_y)
	return w


func _ready() -> void:
	collision_layer = 1 << 4   # enemy_shot
	collision_mask = 1 << 1    # hero
	monitorable = false
	z_index = 2
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, HEIGHT)
	cs.shape = shape
	cs.position = Vector2(0.0, -HEIGHT * 0.5)
	add_child(cs)


func _physics_process(delta: float) -> void:
	global_position.x += float(dir) * speed * delta
	if global_position.x < min_x or global_position.x > max_x:
		queue_free()
		return
	if not _hit:
		for b in get_overlapping_bodies():
			if b.has_method("take_hit") and not bool(b.get("dead")):
				_hit = true
				b.take_hit(damage, global_position.x - float(dir) * 20.0)
				break
	queue_redraw()


func _draw() -> void:
	var f := float(dir)
	var pts := PackedVector2Array([
		Vector2(-WIDTH * 0.5 * f, 0.0), Vector2(WIDTH * 0.2 * f, -HEIGHT),
		Vector2(WIDTH * 0.5 * f, 0.0)])
	draw_colored_polygon(pts, Color(1.0, 0.35, 0.45, 0.85))
	draw_polyline(pts, Color(1, 0.85, 0.9, 0.9), 2.0)
