class_name ShrineLook
extends RefCounted
## The roofed shrine's ceiling and the moonlight that falls through its broken slabs. Visual only.

const ROOF: Shader = preload("res://assets/shaders/shrine_roof.gdshader")
const SHAFT: Shader = preload("res://assets/shaders/light_shaft.gdshader")
const MAX_SHAFTS := 12
const SHAFT_GAP := 7.0  ## cells between two shafts
const ROOF_Y := Kit.WALL_HEIGHT + 0.8


static func roof_material(mood: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROOF
	m.set_shader_parameter("stone", Moods.color(mood, "ambient").darkened(0.5))
	m.set_shader_parameter("beam", Moods.color(mood, "ambient").darkened(0.74))
	return m


## Cells the moon reaches (the same every load): the middle of open floor at one height, away
## from gameplay cells and from each other.
static func shaft_cells(l: LevelLayout) -> Array:
	var out: Array = []
	var bare := GroundCover.bare_cells(l)
	var spots: Array = []
	for row in l.depth:
		for col in l.width:
			if not bare.has(Vector2i(col, row)) and _open(l, col, row):
				spots.append([LevelBuilder.scatter_rng(l, col, row, 120).randf(), Vector2i(col, row)])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for s in spots:
		var at: Vector2i = s[1]
		if out.size() < MAX_SHAFTS and not out.any(func(o: Vector2i) -> bool: return Vector2(o - at).length() < SHAFT_GAP):
			out.append(at)
	return out


static func _open(l: LevelLayout, col: int, row: int) -> bool:
	var h := int(l.cell_at(col, row).get("h", 0))
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := l.cell_at(col + dx, row + dz)
			if str(c.get("piece", "")) != "floor" or int(c.get("h", 0)) != h:
				return false
	return true


static func add_shafts(l: LevelLayout, geometry: Node3D) -> void:
	var cells := shaft_cells(l)
	if cells.is_empty():
		return
	var root := Node3D.new()
	root.name = "Shafts"
	geometry.add_child(root)
	var moon := Moods.color(Moods.of(l), "moon")
	var beam := ShaderMaterial.new()
	beam.shader = SHAFT
	beam.set_shader_parameter("color", moon)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(moon, 0.16)
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Moods.color(Moods.of(l), "horizon").lightened(0.35)
	for at in cells:
		var y := float(int(l.cell_at(at.x, at.y).get("h", 0)))
		var tall := ROOF_Y - y
		var spot := l.world_pos(at.x, at.y, y)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.55
		cone.bottom_radius = 1.15
		cone.height = tall
		cone.radial_segments = 14
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		_part(root, cone, beam, spot + Vector3.UP * tall * 0.5)
		_part(root, _disc(1.15, false), glow, spot + Vector3.UP * (LevelBuilder.FLOOR_JITTER + 0.05))
		_part(root, _disc(0.6, true), hole, spot + Vector3.UP * (tall - 0.02))


static func _part(root: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## A ragged seven-sided patch facing up, or down for a hole in the roof (unseen from above).
static func _disc(radius: float, down: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array = []
	for i in 14:
		var a := TAU * float(i) / 14.0
		var r := radius * (1.0 if i % 2 == 0 else 0.86) if down else radius
		ring.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for i in 14:
		var tri: Array = [Vector3.ZERO, ring[i], ring[(i + 1) % 14]]
		if down:
			tri.reverse()
		for v in tri:
			st.set_normal(Vector3.DOWN if down else Vector3.UP)
			st.add_vertex(v)
	return st.commit()
