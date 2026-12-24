class_name HomeShell
extends Node3D
## The inside of a tiled house without its roof (decor marker `home`: `cells`, its floor): boards
## underfoot, and plastered walls with capiz windows wherever that floor meets a wall cell. Looks
## only: the wall cells behind it are what stops the hero.

const TALL := 2.9
const PLASTER := Color("#b9b2a4")
const DAMP := Color("#6f8a86")


func setup(l: LevelLayout, m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(m.get("id", "")))
	var c0 := LayoutValidator.cell_of(m)
	var origin := l.world_pos(c0.x, c0.y, float(int(l.cell_at(c0.x, c0.y).get("h", 0))))
	var pen := MeshPen.new()
	var boards := MeshPen.new()
	for c in LayoutValidator.marker_cells(m):
		if not l.is_walkable(c.x, c.y):
			continue
		var h := float(int(l.cell_at(c.x, c.y).get("h", 0)))
		var at := l.world_pos(c.x, c.y, h) - origin
		boards.box(at - Vector3(0, 0.02, 0), Vector3(l.cell, 0.1, l.cell), VillageLook.WOOD.darkened(0.35))
		for i in 3:
			var tone := VillageLook.WOOD.lightened(rng.randf_range(0.08, 0.26))
			boards.box(at + Vector3(0, 0.03, (float(i) - 1.0) * l.cell / 3.0), Vector3(l.cell, 0.1, l.cell / 3.0 - 0.05), tone)
		for d: Vector2i in LayoutValidator.NEIGHBOURS:
			if str(l.cell_at(c.x + d.x, c.y + d.y).get("piece", "")) == "wall":
				_wall(pen, rng, at + Vector3(d.x, 0, d.y) * l.cell * 0.5, atan2(float(-d.x), float(-d.y)), l.cell, (c.x + c.y) % 3)
	for p: MeshPen in [pen, boards]:
		var mi := MeshInstance3D.new()
		var mat := Flora.material(Color.WHITE)
		if p == boards:  # a floor doesn't dissolve near the camera
			mat = mat.duplicate() as ShaderMaterial
			mat.set_shader_parameter("fade_near", -2.0)
			mat.set_shader_parameter("fade_far", -1.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = p.commit(mat)
		add_child(mi)


## One cell of wall, its face looking along `yaw` (+Z of the piece).
static func _wall(pen: MeshPen, rng: RandomNumberGenerator, at: Vector3, yaw: float, w: float, kind: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	pen.box(at + Vector3(0, TALL * 0.5, 0), Vector3(w, TALL, 0.3), PLASTER.darkened(rng.randf() * 0.08), b)
	pen.box(at + b * Vector3(0, 0.35, 0.06), Vector3(w, 0.7, 0.3), DAMP, b)  # how high the water once stood
	pen.box(at + b * Vector3(0, TALL, 0), Vector3(w + 0.1, 0.22, 0.46), VillageLook.WOOD, b)
	pen.box(at + b * Vector3(-w * 0.5, TALL * 0.5, 0.1), Vector3(0.2, TALL, 0.3), VillageLook.WOOD.darkened(0.15), b)
	match kind:
		0:  # a capiz window
			pen.box(at + b * Vector3(0, 1.75, 0.15), Vector3(1.25, 1.05, 0.08), VillageLook.WOOD.darkened(0.25), b)
			for i in 6:
				pen.box(at + b * Vector3(-0.38 + 0.38 * float(i % 3), 1.51 + 0.46 * float(i / 3), 0.2), Vector3(0.32, 0.4, 0.04),
						VillageLook.CAPIZ if rng.randf() < 0.6 else Color("#8fa8b0"), b)
		1:
			if rng.randf() < 0.45:  # a picture gone pale
				pen.box(at + b * Vector3(0, 1.75, 0.17), Vector3(0.62, 0.78, 0.06), VillageLook.WOOD.darkened(0.3), b)
				pen.box(at + b * Vector3(0, 1.75, 0.2), Vector3(0.48, 0.64, 0.05), Color("#c8d4cc"), b)
