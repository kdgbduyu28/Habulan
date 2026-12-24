class_name HookAnchor
extends Area3D
## A throwing stone with a ring post across the gap (marker `hook`: `to` [col, row]). With the
## Wind Hook the hero throws from here and is pulled over to it.

const ITEM := "wind_hook"
const SPEED := 13.0
const RING := Color("#7fe0ff")

var marker_id := ""
var dest := Vector3.ZERO

var _rope: MeshInstance3D = null


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("interactable")
	add_to_group("hook")
	collision_layer = 32
	collision_mask = 0
	monitoring = false
	var at := LayoutValidator.cell_of(m)
	var to := LayoutValidator.to_cell(m)
	var here := l.world_pos(at.x, at.y, float(LevelBuilder.floor_height(l.cell_at(at.x, at.y))))
	if to.x >= 0:
		dest = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y))))
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.6
	add_child(cs)
	var way := dest - here
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
	var pen := MeshPen.new()
	pen.box(Vector3(0, 0.06, 0), Vector3(1.2, 0.12, 1.2), Color("#6f7078"))
	for s: float in [-1.0, 1.0]:  # an arrow cut in the stone
		pen.box(way * 0.12 + way.cross(Vector3.UP) * 0.16 * s + Vector3(0, 0.13, 0), Vector3(0.1, 0.03, 0.55), RING,
				Basis(Vector3.UP, atan2(way.x, way.z) - 0.7 * s))
	# The post stands a step behind the landing, out of the hero's way.
	var post := dest - here + way * 0.75
	pen.box(post + Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2), Color("#6b4a30"))
	for i in 10:
		var a := TAU * float(i) / 10.0
		pen.box(post + Vector3(0, 2.3, 0) + (way.cross(Vector3.UP) * cos(a) + Vector3.UP * sin(a)) * 0.32, Vector3(0.12, 0.12, 0.12), RING)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.35))
	add_child(mi)
	_rope = LevelBuilder.box_mesh(Vector3(0.05, 0.05, 1.0), Vector3.ZERO, Color("#d8b77a"))
	_rope.visible = false
	_rope.top_level = true
	add_child(_rope)


func open_to_hero() -> bool:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	var s := level._save() if level != null else null
	return s != null and s.upgrades.has(ITEM)


func prompt() -> String:
	return "Throw the Wind Hook" if open_to_hero() else "Needs the Wind Hook"


func prompt_enabled() -> bool:
	return open_to_hero()


func interact(hero: Hero) -> void:
	if not open_to_hero():
		return
	var a := hero.global_position
	var b := dest + Vector3.UP * 0.05
	var top := maxf(a.y, b.y) + 0.9
	var path := func(t: float) -> Vector3:
		var p := a.lerp(b, t)
		p.y = lerpf(lerpf(a.y, top, minf(1.0, t * 3.0)), b.y, clampf((t - 0.75) * 4.0, 0.0, 1.0))
		_draw_rope(p)
		return p
	var time := maxf(0.35, a.distance_to(b) / SPEED)
	if hero.traversal.start_ride(path, time, dest):
		Audio.sfx("whoosh_big", 1.2)
		Audio.sfx_at("ring", dest, 1.0)
		get_tree().create_timer(time + 0.05).timeout.connect(func() -> void: _rope.visible = false)


func _draw_rope(from: Vector3) -> void:
	var a := from + Vector3.UP * 1.0
	var b := dest + Vector3.UP * 2.3
	var d := b - a
	if d.length() < 0.3:
		_rope.visible = false
		return
	_rope.visible = true
	_rope.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, d.length())), a + d * 0.5)
