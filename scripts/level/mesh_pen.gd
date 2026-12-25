class_name MeshPen
extends RefCounted
## Draws low-poly, vertex-coloured shapes into one mesh: the building blocks of Flora and
## Landmarks. Every triangle is wound to face its normal, so two-sided plants light correctly.

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()


func size() -> int:
	return _v.size() / 3


func commit(material: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material)
	return m


## One triangle with a normal and a colour per corner (Godot's front faces are clockwise).
func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
		var t := b; b = c; c = t
		var tn := nb; nb = nc; nc = tn
		var tc := cb; cb = cc; cc = tc
	_v.append(a); _v.append(b); _v.append(c)
	_n.append(na); _n.append(nb); _n.append(nc)
	_c.append(ca); _c.append(cb); _c.append(cc)


func flat_tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	tri(a, b, c, n, n, n, col, col, col)


## A flat quad facing `n`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	flat_tri(a, b, c, n, col)
	flat_tri(a, c, d, n, col)


## A box centred on `at`, turned by `basis`.
func box(at: Vector3, dims: Vector3, col: Color, basis := Basis.IDENTITY) -> void:
	var h := dims * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var w := Vector3.ZERO
			w[(axis + 2) % 3] = h[(axis + 2) % 3]
			var o := n * h[axis]
			quad(at + basis * (o - u - w), at + basis * (o + u - w), at + basis * (o + u + w),
					at + basis * (o - u + w), basis * n, col)


## A tapering tube through `points`; `r0` to `r1` thick. Sway (alpha) rises from s0 to s1.
func tube(points: Array, r0: float, r1: float, sides: int, col: Color, s0 := 0.0, s1 := 0.0) -> void:
	var rings: Array = []
	var last := points.size() - 1
	for i in points.size():
		var p: Vector3 = points[i]
		var ahead: Vector3 = points[mini(i + 1, last)]
		var back: Vector3 = points[maxi(i - 1, 0)]
		var axis := (ahead - back).normalized()
		var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
		var up := side.cross(axis)
		var t := float(i) / float(maxi(last, 1))
		var ring: Array = []
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var n := side * cos(a) + up * sin(a)
			ring.append([p + n * lerpf(r0, r1, t), n])
		rings.append([ring, Color(col, lerpf(s0, s1, t))])
	for i in last:
		var ra: Array = rings[i][0]
		var rb: Array = rings[i + 1][0]
		var ca: Color = rings[i][1]
		var cb: Color = rings[i + 1][1]
		for k in sides:
			var j := (k + 1) % sides
			tri(ra[k][0], ra[j][0], rb[j][0], ra[k][1], ra[j][1], rb[j][1], ca, ca, cb)
			tri(ra[k][0], rb[j][0], rb[k][0], ra[k][1], rb[j][1], rb[k][1], ca, cb, cb)


## A lumpy crown: a squashed ball, `lump` rough, shaded from `low` underneath to `high` on top.
func blob(at: Vector3, radii: Vector3, low: Color, high: Color, rng: RandomNumberGenerator,
		lump := 0.16, sway := 0.5, segs := 7, rings := 4) -> void:
	var pts: Array = []
	for r in rings + 1:
		var v := PI * float(r) / float(rings)
		var row: Array = []
		var turn := 0.5 if r % 2 == 1 else 0.0
		for s in segs:
			var a := TAU * (float(s) + turn) / float(segs)
			var d := Vector3(cos(a) * sin(v), cos(v), sin(a) * sin(v))
			row.append([d, 1.0 + rng.randf_range(-lump, lump)])
		if r == 0 or r == rings:  # the poles are one point
			for s in segs:
				row[s] = row[0]
		pts.append(row)
	for r in rings:
		for s in segs:
			var j := (s + 1) % segs
			var q := [pts[r][s], pts[r][j], pts[r + 1][j], pts[r + 1][s]]
			var p: Array = []
			var n: Array = []
			var c: Array = []
			for e in q:
				var d: Vector3 = e[0]
				p.append(at + d * radii * float(e[1]))
				n.append((d / radii).normalized())
				c.append(Color(low.lerp(high, smoothstep(-0.5, 0.8, d.y)), sway))
			if r > 0:
				tri(p[0], p[1], p[2], n[0], n[1], n[2], c[0], c[1], c[2])
			if r < rings - 1:
				tri(p[0], p[2], p[3], n[0], n[2], n[3], c[0], c[2], c[3])


## A leaf that leaves `at` toward `yaw`, rises by `rise` and droops by `droop`; `fold` tips its two
## halves into a shallow V. Dark rib, lighter edge.
func leaf(at: Vector3, yaw: float, length: float, width: float, rise: float, droop: float,
		col: Color, steps := 3, sway := 1.0, fold := 0.25) -> void:
	var out := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := Vector3(out.z, 0.0, -out.x)
	var prev: Array = []
	for i in steps + 1:
		var t := float(i) / float(steps)
		var mid := at + out * length * t + Vector3.UP * (rise * t - droop * t * t)
		var w := width * 0.5 * sin(PI * clampf(t * 0.86 + 0.12, 0.0, 1.0))
		if i == steps:
			w = 0.0
		var lift := Vector3.UP * w * fold
		var row := [mid - side * w + lift, mid, mid + side * w + lift, Color(col, sway * t)]
		if i > 0:
			var ca: Color = prev[3]
			var cb: Color = row[3]
			var da := Color(ca.darkened(0.22), ca.a)
			var db := Color(cb.darkened(0.22), cb.a)
			var nl := (Vector3.UP - side * 0.35).normalized()
			var nr := (Vector3.UP + side * 0.35).normalized()
			tri(prev[0], prev[1], row[1], nl, nl, nl, ca, da, db)
			tri(prev[0], row[1], row[0], nl, nl, nl, ca, db, cb)
			tri(prev[1], prev[2], row[2], nr, nr, nr, da, ca, cb)
			tri(prev[1], row[2], row[1], nr, nr, nr, da, cb, db)
		prev = row


## Every triangle of another mesh, moved by `t` and painted `col`.
func add_mesh(mesh: Mesh, t: Transform3D, col: Color) -> void:
	var turn := t.basis.inverse().transposed()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = arrays[Mesh.ARRAY_INDEX]
		else:
			order = PackedInt32Array(range(at.size()))
		for i in range(0, order.size() - 2, 3):
			var a := order[i]
			var b := order[i + 1]
			var c := order[i + 2]
			tri(t * at[a], t * at[b], t * at[c], (turn * ns[a]).normalized(), (turn * ns[b]).normalized(),
					(turn * ns[c]).normalized(), col, col, col)
