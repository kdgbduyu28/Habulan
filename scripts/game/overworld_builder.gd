class_name OverworldBuilder
extends RefCounted
## Builds the open field: ground, map edges, the river with two bridges, the barrio,
## dirt paths to each entrance, and seeded trees/rocks (denser to the north).
## The field spans x -50..50 and z +15..-215; the barrio sits at the south end.

const NAT := "res://assets/kaykit/nature/"
const MIN_X := -50.0
const MAX_X := 50.0
const MIN_Z := -215.0
const MAX_Z := 15.0
const RIVER_Z := -45.0
const RIVER_W := 6.0
const BRIDGES := [-20.0, 20.0]
const BARRIO := Vector3(0, 0, 6)
const PROP_SCALE := 3.2
const TREES := ["decoration/nature/tree_single_A", "decoration/nature/tree_single_B",
	"decoration/nature/trees_A_medium", "decoration/nature/trees_B_medium",
	"decoration/nature/trees_A_small", "decoration/nature/trees_B_small",
	"decoration/nature/trees_A_large", "decoration/nature/trees_B_large"]
const ROCKS := ["decoration/nature/rock_single_A", "decoration/nature/rock_single_B",
	"decoration/nature/rock_single_C", "decoration/nature/rock_single_D", "decoration/nature/rock_single_E"]

var rng := RandomNumberGenerator.new()
var _paths: Array = [] # of [Vector2 a, Vector2 b]


static func nat(name: String) -> String:
	return NAT + name + ".gltf"


func build(parent: Node3D) -> void:
	rng.seed = 20261120
	_ground(parent, Vector3((MIN_X + MAX_X) * 0.5, 0, (MIN_Z + MAX_Z) * 0.5), Vector2(MAX_X - MIN_X + 40, MAX_Z - MIN_Z + 40))
	_edges(parent)
	_river(parent)
	_barrio(parent)
	for id in Db.dungeon_ids():
		var d := Db.dungeon(id)
		var p := Vector2(d.overworld_pos[0], d.overworld_pos[1] + 4.0)
		var start := Vector2(BARRIO.x, BARRIO.z - 6.0)
		_path(parent, start + (p - start).normalized() * 5.0, p)
	_scatter(parent)


func build_props_only(parent: Node3D, count: int) -> void:
	rng.seed = 7
	_ground(parent, Vector3.ZERO, Vector2(80, 80))
	for i in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 16.0)
		var list := TREES if i % 3 else ROCKS
		Models.prop(nat(list[rng.randi() % list.size()]), parent, Vector3(cos(a) * r, 0, sin(a) * r),
			rng.randf() * TAU, PROP_SCALE, false)


func _ground(parent: Node3D, center: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	var grad := Gradient.new()
	grad.set_color(0, Color("#5d8f3e"))
	grad.set_color(1, Color("#7fae4f"))
	tex.color_ramp = grad
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(size.x / 24.0, size.y / 24.0, 1)
	mat.roughness = 1.0
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)


func _edges(parent: Node3D) -> void:
	var cx := (MIN_X + MAX_X) * 0.5
	var cz := (MIN_Z + MAX_Z) * 0.5
	Models.add_box_collider(parent, Vector3(cx, 2, MAX_Z + 1), Vector3(MAX_X - MIN_X, 4, 2))
	Models.add_box_collider(parent, Vector3(cx, 2, MIN_Z - 1), Vector3(MAX_X - MIN_X, 4, 2))
	Models.add_box_collider(parent, Vector3(MIN_X - 1, 2, cz), Vector3(2, 4, MAX_Z - MIN_Z))
	Models.add_box_collider(parent, Vector3(MAX_X + 1, 2, cz), Vector3(2, 4, MAX_Z - MIN_Z))
	# A tree line around the edge so the boundary reads as forest, not an invisible wall.
	var z := MAX_Z
	while z > MIN_Z:
		for x in [MIN_X - 3.0, MAX_X + 3.0]:
			Models.prop(nat(TREES[rng.randi() % TREES.size()]), parent, Vector3(x + rng.randf_range(-1, 1), 0, z),
				rng.randf() * TAU, PROP_SCALE * 1.3, false)
		z -= 7.0
	var x := MIN_X
	while x < MAX_X:
		for zz in [MAX_Z + 3.0, MIN_Z - 3.0]:
			Models.prop(nat(TREES[rng.randi() % TREES.size()]), parent, Vector3(x, 0, zz + rng.randf_range(-1, 1)),
				rng.randf() * TAU, PROP_SCALE * 1.3, false)
		x += 7.0


func _river(parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(MAX_X - MIN_X + 20, RIVER_W)
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#3f86b8")
	mat.metallic = 0.1
	mat.roughness = 0.15
	mi.material_override = mat
	mi.position = Vector3(0, 0.03, RIVER_Z)
	parent.add_child(mi)
	# Blocked except at the bridges.
	var gaps: Array = BRIDGES.duplicate()
	gaps.sort()
	var start := MIN_X
	for g in gaps + [MAX_X + 3.0]:
		var end: float = g - 3.0 if g <= MAX_X else MAX_X
		if end > start:
			Models.add_box_collider(parent, Vector3((start + end) * 0.5, 1, RIVER_Z), Vector3(end - start, 2, RIVER_W - 1))
		start = g + 3.0
	for b in BRIDGES:
		Models.prop(nat("buildings/neutral/building_bridge_A"), parent, Vector3(b, 0, RIVER_Z), PI * 0.5, PROP_SCALE * 1.5, false)
		_paths.append([Vector2(b, RIVER_Z + 8), Vector2(b, RIVER_Z - 8)])
	for i in 10:
		var x := rng.randf_range(MIN_X, MAX_X)
		if absf(x - BRIDGES[0]) > 5 and absf(x - BRIDGES[1]) > 5:
			Models.prop(nat("decoration/nature/waterlily_A"), parent, Vector3(x, 0.02, RIVER_Z + rng.randf_range(-2, 2)),
				rng.randf() * TAU, PROP_SCALE, false)


func _barrio(parent: Node3D) -> void:
	var homes := [[Vector3(-15, 0, 10), "building_home_A_red", 0.4], [Vector3(15, 0, 11), "building_home_B_red", -0.5],
		[Vector3(-22, 0, 1), "building_home_B_red", 1.2], [Vector3(22, 0, 2), "building_home_A_red", -1.1],
		[Vector3(9, 0, 11), "building_market_red", PI], [Vector3(-7, 0, 9), "building_well_red", 0.0]]
	for h in homes:
		Models.prop(nat("buildings/red/" + h[1]), parent, h[0], h[2], PROP_SCALE * 1.3, true)
	for p in [Vector3(4, 0, 12), Vector3(12, 0, 7), Vector3(-11, 0, 12)]:
		Models.prop(nat("decoration/props/barrel"), parent, p, rng.randf() * TAU, PROP_SCALE, true)
	Models.prop(nat("decoration/props/crate_A_big"), parent, Vector3(11, 0, 8.5), 0.3, PROP_SCALE, true)
	Models.prop(nat("decoration/props/flag_red"), parent, Vector3(0, 0, 13), 0.0, PROP_SCALE, false)


func _path(parent: Node3D, a: Vector2, b: Vector2) -> void:
	_paths.append([a, b])
	var len := a.distance_to(b)
	var steps := int(len / 3.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#9c7d52")
	mat.roughness = 1.0
	for i in steps:
		var t := (i + 0.5) / steps
		var p := a.lerp(b, t)
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.7 + rng.randf() * 0.4, 3.2)
		mi.mesh = plane
		mi.material_override = mat
		parent.add_child(mi)
		mi.position = Vector3(p.x, 0.02, p.y)
		mi.rotation.y = atan2(b.x - a.x, b.y - a.y) + rng.randf_range(-0.15, 0.15)


func _near_path(p: Vector2, margin: float) -> bool:
	for seg in _paths:
		if _seg_dist(p, seg[0], seg[1]) < margin:
			return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _scatter(parent: Node3D) -> void:
	var entrances: Array = []
	for id in Db.dungeon_ids():
		var d := Db.dungeon(id)
		entrances.append(Vector2(d.overworld_pos[0], d.overworld_pos[1]))
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 2000:
		tries += 1
		var x := rng.randf_range(MIN_X + 3, MAX_X - 3)
		var z := rng.randf_range(MIN_Z + 3, MAX_Z - 3)
		var p := Vector2(x, z)
		var density := remap(z, MAX_Z, MIN_Z, 0.25, 1.0)
		if rng.randf() > density:
			continue
		if p.distance_to(Vector2(BARRIO.x, BARRIO.z)) < 26.0 or absf(z - RIVER_Z) < RIVER_W:
			continue
		if _near_path(p, 4.0):
			continue
		var bad := false
		for e in entrances:
			if p.distance_to(e) < 9.0:
				bad = true
				break
		if bad:
			continue
		var rock := rng.randf() < 0.25
		var list := ROCKS if rock else TREES
		Models.prop(nat(list[rng.randi() % list.size()]), parent, Vector3(x, 0, z), rng.randf() * TAU,
			PROP_SCALE * rng.randf_range(0.85, 1.25), true)
		placed += 1
	# A few hills for silhouette.
	for i in 8:
		var x := rng.randf_range(MIN_X + 6, MAX_X - 6)
		var z := rng.randf_range(MIN_Z + 10, RIVER_Z - 10)
		if not _near_path(Vector2(x, z), 8.0):
			Models.prop(nat("decoration/nature/hill_single_" + ["A", "B"][i % 2]), parent, Vector3(x, 0, z),
				rng.randf() * TAU, PROP_SCALE * 1.6, true)
