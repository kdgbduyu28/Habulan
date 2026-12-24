class_name ThornWall
extends StaticBody3D
## A bramble grown across the way (marker `thorn_wall`: `cells`, default its own). HITS blows from
## anyone cut it down, a heavy blow counts twice, and a spark burns it at once. A puzzle source:
## on once it is gone.

signal active_changed(on: bool)

const HITS := 4
const HEIGHT := 2.6
const BURN_TIME := 0.9
const THORN := Color("#6a3f4a")

var marker_id := ""

var _left := HITS
var _gone := false
var _hurtbox: Hurtbox = null
var _mesh: MeshInstance3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("thorn_wall")
	collision_layer = 1 | 64
	collision_mask = 0
	var cells := LayoutValidator.marker_cells(m)
	if cells.is_empty():
		cells.append(LayoutValidator.cell_of(m))
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	var box := BoxShape3D.new()
	box.size = Vector3(l.cell, HEIGHT, l.cell)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for c in cells:
		var at := l.world_pos(c.x, c.y, float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))) - pos
		lo = lo.min(at)
		hi = hi.max(at)
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = at + Vector3(0, HEIGHT * 0.5, 0)
		add_child(cs)
		_bramble(pen, rng, at)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = pen.commit(Flora.material(Color.WHITE, 0.08))
	add_child(_mesh)
	var span := hi - lo + Vector3(l.cell + 0.6, HEIGHT, l.cell + 0.6)
	_hurtbox = LevelBuilder.make_hurtbox(self, span, (lo + hi) * 0.5 + Vector3(0, HEIGHT * 0.5, 0))
	add_child(_hurtbox)


static func _bramble(pen: MeshPen, rng: RandomNumberGenerator, at: Vector3) -> void:
	for i in 8:
		var a := TAU * float(i) / 8.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var top := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(1.5, 2.6), rng.randf_range(-0.5, 0.5))
		var pts: Array[Vector3] = [at + d * 0.85 - Vector3.UP * 0.1, at + d * 0.95 + Vector3.UP * top.y * 0.6, at + top, at - d * 0.6 + Vector3.UP * top.y * 0.45]
		pen.tube(pts, 0.13, 0.06, 5, THORN if i % 2 else Color("#4a3a38"), 0.0, 0.2)
		for k in 5:
			var p := pts[k % 3].lerp(pts[k % 3 + 1], rng.randf())
			var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.8), rng.randf_range(-1, 1)).normalized()
			pen.tube([p, p + out * 0.32], 0.05, 0.004, 3, Color("#e8c8a0"))
	for i in 5:
		var p := at + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.6, 2.2), rng.randf_range(-0.8, 0.8))
		pen.leaf(p, rng.randf() * TAU, 0.34, 0.16, 0.1, 0.12, Color("#5a7a3a"), 1, 0.5)
		pen.box(p + Vector3(0.1, 0.15, 0), Vector3(0.12, 0.12, 0.12), Color("#e0405a"))


func is_active() -> bool:
	return _gone


func take_hit(info: HitInfo) -> void:
	if _gone or info == null or info.element == "gust":
		return
	if info.element == "spark":
		burn()
		return
	_left -= 2 if info.heavy else 1
	Audio.sfx_at("twig", global_position, 0.8, 4.0)
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_mesh, "scale", Vector3(1.05, 0.94, 1.05), 0.05)
		tw.tween_property(_mesh, "scale", Vector3.ONE, 0.1)
	if _left <= 0:
		_clear(0.25)


func burn() -> void:
	if _gone:
		return
	Audio.sfx_at("fire_whoosh", global_position)
	_mesh.material_override = Flora.material(Color("#ff8a3a"), 1.0)
	_clear(BURN_TIME)


func _clear(time: float) -> void:
	_gone = true
	set_deferred("collision_layer", 0)
	_hurtbox.set_deferred("collision_layer", 0)
	_hurtbox.set_deferred("monitorable", false)
	active_changed.emit(true)
	if not is_inside_tree():
		_mesh.visible = false
		return
	Audio.sfx_at("twig", global_position, 0.6, 5.0)
	var lv := get_tree().get_first_node_in_group("level") as Level
	if lv != null:
		lv.dust(global_position + Vector3.UP, 12, 1.5)
	var tw := create_tween()
	tw.tween_property(_mesh, "scale", Vector3(1.0, 0.02, 1.0), time)
	tw.tween_callback(func() -> void: _mesh.visible = false)
