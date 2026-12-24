class_name Ramparts
extends RefCounted
## The Shadow Citadel's upper rooms stand higher than its walls are drawn, under the open sky. This
## puts battlements on every wall cell beside a floor of 2 m or more, where the walls' collision
## already is. One mesh for the whole level.

const RAISED := 2
const UP := 1.15
const STONE := Color("#8a84a8")
const CAP := Color("#aaa4c4")


## The top of the parapet over each wall cell that needs one.
static func cells(l: LevelLayout) -> Dictionary:
	var out := {}
	for row in l.depth:
		for col in l.width:
			if str(l.cell_at(col, row).get("piece", "")) != "wall":
				continue
			var top := -1
			for y in range(-1, 2):
				for x in range(-1, 2):
					var c := l.cell_at(col + x, row + y)
					if ["floor", "ramp", "bridge"].has(str(c.get("piece", ""))):
						top = maxi(top, LevelBuilder.floor_height(c))
			if top >= RAISED:
				out[Vector2i(col, row)] = float(top)
	return out


static func build(l: LevelLayout, parent: Node3D) -> MeshInstance3D:
	var tops := cells(l)
	if tops.is_empty():
		return null
	var pen := MeshPen.new()
	var w := l.cell
	for c: Vector2i in tops:
		var at := l.world_pos(c.x, c.y, 0.0)
		at.y = 0.0
		var h := float(tops[c]) + UP
		pen.box(at + Vector3.UP * (h * 0.5 + 0.2), Vector3(w, h - 0.4, w), STONE)
		pen.box(at + Vector3.UP * (h + 0.06), Vector3(w + 0.12, 0.16, w + 0.12), CAP)
		if (c.x + c.y) % 2 == 0:
			pen.box(at + Vector3.UP * (h + 0.5), Vector3(w * 0.62, 0.75, w * 0.62), STONE)
	var mi := MeshInstance3D.new()
	mi.name = "Ramparts"
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.0))
	parent.add_child(mi)
	return mi
