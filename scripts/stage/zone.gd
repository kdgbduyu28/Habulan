class_name Zone
extends Area2D
## Generic timed damage area: Patintero Line (static chalk rectangle), Spinning Defense
## (tops orbiting the hero) and Shield Bash's hit box (follows the hero, mirrored by facing).
## Configure through Zone.spawn(parent, at, params); every key is a property below.
## Targets: anything on the enemy layer with `hit(amount, tag_bonus)`. If a target has
## `knockback(vx: float)` it is called, otherwise the target is nudged along x.

signal expired

var duration := 1.0
## Seconds between damage ticks (0.05 = checked every few frames; per_target throttles hits).
var tick := 0.05
## Per-target re-hit cooldown in seconds (0 = every tick).
var per_target := 0.0
## Returns the damage of one hit (the kit rolls crits per call). Empty = no damage.
var damage_fn := Callable()
var tag_bonus := {}
## Enemies inside are pushed away from the zone centre at this speed (px/s).
var push_out := 0.0
## Horizontal impulse (px/s) away from the follow target (or zone centre).
var knockback := 0.0
## Enemy shots touching the zone are destroyed.
var blocks_shots := false
var follow: Node2D
var offset := Vector2.ZERO
## Rectangle size when orbit_count == 0 (centred on the zone origin).
var size := Vector2(100, 100)
var orbit_count := 0
var orbit_radius := 70.0
var orbit_speed := 5.0
var top_radius := 16.0
## "rect" (chalk lines), "tops" (orbit visuals), "none".
var style := "rect"
var color := Color(0.95, 0.92, 0.8)

var age := 0.0
var _tick_t := 0.0
var _cd := {}
var _angle := 0.0
var _orbit_shapes: Array[CollisionShape2D] = []


static func spawn(parent: Node, at: Vector2, params: Dictionary) -> Zone:
	var z := Zone.new()
	for k in params:
		z.set(k, params[k])
	parent.add_child(z)
	z.global_position = at
	z._sync_follow()
	return z


func _ready() -> void:
	collision_layer = 0
	collision_mask = (1 << 2) | ((1 << 4) if blocks_shots else 0)
	monitorable = false
	z_index = 3
	if orbit_count > 0:
		for i in orbit_count:
			var cs := CollisionShape2D.new()
			var sh := CircleShape2D.new()
			sh.radius = top_radius
			cs.shape = sh
			add_child(cs)
			_orbit_shapes.append(cs)
		_place_orbit()
	else:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)


func _physics_process(delta: float) -> void:
	age += delta
	if age >= duration:
		expired.emit()
		queue_free()
		return
	_sync_follow()
	if orbit_count > 0:
		_angle += orbit_speed * delta
		_place_orbit()
	if blocks_shots:
		_block_shots()
	if push_out > 0.0:
		_push(delta)
	_tick_t -= delta
	if _tick_t <= 0.0:
		_tick_t += tick
		_damage_targets()
	queue_redraw()


## Zone centre world x (used by kits to test whether the hero stands inside).
func centre_x() -> float:
	return global_position.x


func _sync_follow() -> void:
	if follow == null or not is_instance_valid(follow):
		return
	var f := 1.0
	var fv: Variant = follow.get("facing")
	if fv != null and int(fv) < 0:
		f = -1.0
	global_position = follow.global_position + Vector2(offset.x * f, offset.y)


func _place_orbit() -> void:
	for i in _orbit_shapes.size():
		var a := _angle + TAU * i / float(_orbit_shapes.size())
		_orbit_shapes[i].position = Vector2(cos(a), sin(a)) * orbit_radius


func _enemies() -> Array:
	var out := []
	for n in get_overlapping_bodies():
		if n.has_method("hit"):
			out.append(n)
	for n in get_overlapping_areas():
		if n.has_method("hit"):
			out.append(n)
	return out


func _block_shots() -> void:
	for a in get_overlapping_areas():
		if a.has_method("blocked") and not a.has_method("hit"):
			a.blocked()


func _origin_x() -> float:
	return follow.global_position.x if follow != null and is_instance_valid(follow) else global_position.x


func _push(delta: float) -> void:
	for n in _enemies():
		var e := n as Node2D
		if e == null:
			continue
		var dir := 1.0 if e.global_position.x >= global_position.x else -1.0
		e.global_position.x += dir * push_out * delta


func _damage_targets() -> void:
	for n in _enemies():
		var id: int = n.get_instance_id()
		if per_target > 0.0 and age < float(_cd.get(id, -1e9)) + per_target:
			continue
		_cd[id] = age
		if damage_fn.is_valid():
			n.hit(int(damage_fn.call()), tag_bonus)
		if knockback > 0.0:
			_knock(n)


func _knock(n: Node) -> void:
	var e := n as Node2D
	if e == null:
		return
	var dir := 1.0 if e.global_position.x >= _origin_x() else -1.0
	if n.has_method("knockback"):
		n.knockback(dir * knockback)
	else:
		e.global_position.x += dir * knockback * 0.12


func _draw() -> void:
	match style:
		"rect":
			var r := Rect2(-size * 0.5, size)
			var fade := clampf((duration - age) / 0.5, 0.0, 1.0)
			draw_rect(r, Color(color, 0.08 * fade))
			var dash := 18.0
			for edge in [[r.position, Vector2(r.end.x, r.position.y)],
					[Vector2(r.position.x, r.end.y), r.end]]:
				var a: Vector2 = edge[0]
				var b: Vector2 = edge[1]
				var length := a.distance_to(b)
				var dir := (b - a) / length
				var d := 0.0
				while d < length:
					draw_line(a + dir * d, a + dir * minf(d + dash, length), Color(color, 0.9 * fade), 4.0)
					d += dash * 1.8
			draw_line(Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), Color(color, 0.9 * fade), 5.0)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Color(color, 0.9 * fade), 5.0)
		"tops":
			for i in orbit_count:
				var a := _angle + TAU * i / float(orbit_count)
				draw_set_transform(Vector2(cos(a), sin(a)) * orbit_radius, age * 14.0)
				PlaceholderArt.draw_projectile(self, "top", top_radius)
			draw_set_transform(Vector2.ZERO, 0.0)
			draw_arc(Vector2.ZERO, orbit_radius, 0.0, TAU, 32, Color(1, 1, 1, 0.12), 2.0)
