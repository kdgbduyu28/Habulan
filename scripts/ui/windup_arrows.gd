class_name WindupArrows
extends RefCounted
## The red arrow at the screen edge while an enemy nearby winds up an attack off screen. Pure
## maths plus the drawing. (A hidden wisp counts: its wind-up is always visible by design.)

const NEAR := 13.0
## The states that announce an attack ("screech" is the Aswang's dive tell).
const TELLS: PackedStringArray = ["windup", "screech", "wind_sweep", "wind_slam", "wind_gears", "pulse"]
const SIDE := 54.0
const TOP := 120.0
const BOTTOM := 70.0
## Touch: the arrow keeps this far from the right edge, clear of the button arc.
const TOUCH_RIGHT := 330.0
const RED := Color("#ff3b30")


## The enemies about to strike within NEAR of the hero.
static func threats(nodes: Array, hero_pos: Vector3) -> Array:
	var out: Array = []
	for n in nodes:
		if not is_instance_valid(n) or not n is Node3D or not n.has_method("state"):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		if (TELLS.has(str(n.call("state"))) or WorldPacks.list("tells").has(str(n.call("state")))) and (n as Node3D).global_position.distance_to(hero_pos) <= NEAR:
			out.append(n)
	return out


static func on_screen(camera: Camera3D, p: Vector3, size: Vector2) -> bool:
	return not camera.is_position_behind(p) and Rect2(Vector2.ZERO, size).has_point(camera.unproject_position(p))


## Unit screen direction toward `p` for a camera at `cam`: straight projection in front, and
## behind the camera left/right and down (further behind = further down).
static func direction(cam: Transform3D, p: Vector3) -> Vector2:
	var l := cam.affine_inverse() * p
	var d := Vector2(l.x, l.z) if l.z >= 0.0 else Vector2(l.x, -l.y)
	return d.normalized() if d.length() > 0.001 else Vector2.DOWN


## Where on the inset screen edge an arrow in direction `d` sits.
static func edge_spot(d: Vector2, size: Vector2, touch := false) -> Vector2:
	var r := Rect2(SIDE, TOP, size.x - 2.0 * SIDE, size.y - TOP - BOTTOM)
	var c := size * 0.5
	var t := INF
	if absf(d.x) > 0.0001:
		t = minf(t, ((r.end.x if d.x > 0.0 else r.position.x) - c.x) / d.x)
	if absf(d.y) > 0.0001:
		t = minf(t, ((r.end.y if d.y > 0.0 else r.position.y) - c.y) / d.y)
	var p := c + d * t
	if touch and p.y > size.y * 0.25:
		p.x = minf(p.x, size.x - TOUCH_RIGHT)
	return p


static func draw(canvas: Control, camera: Camera3D, nodes: Array, hero_pos: Vector3, touch: bool) -> void:
	if camera == null:
		return
	for n in threats(nodes, hero_pos):
		var at := EnemyBars.bar_point(n)
		if on_screen(camera, at, canvas.size):
			continue
		var d := direction(camera.global_transform, at)
		draw_arrow(canvas, edge_spot(d, canvas.size, touch), d)


static func draw_arrow(canvas: Control, p: Vector2, d: Vector2) -> void:
	var s := 1.0 + 0.14 * sin(Time.get_ticks_msec() * 0.02)
	var side := d.orthogonal()
	var pts := PackedVector2Array([p + d * 32.0 * s, p - d * 20.0 * s + side * 18.0 * s,
			p - d * 8.0 * s, p - d * 20.0 * s - side * 18.0 * s])
	canvas.draw_circle(p, 40.0 * s, Color(RED, 0.22))
	var edge := pts.duplicate()
	edge.append(pts[0])
	canvas.draw_polyline(edge, UiKit.INK, 10.0, true)
	canvas.draw_colored_polygon(pts, RED)
