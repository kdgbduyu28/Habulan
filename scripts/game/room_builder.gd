class_name RoomBuilder
extends RefCounted
## Builds a rectangular dungeon room out of KayKit tiles. A room of size [w, h] tiles spans
## x in [origin.x - W/2, origin.x + W/2] and z in [origin.z - H, origin.z]: entry on the
## south edge (z = origin.z), exit on the north edge.

const KIT := "res://assets/kaykit/dungeon/"
const FALLBACK_TILE := 4.0

static var _tile := 0.0


## Tile size measured from the floor model (falls back to 4 m).
static func tile() -> float:
	if _tile <= 0.0:
		_tile = FALLBACK_TILE
		var probe := Models.instance(KIT + "floor_tile_large.glb")
		var aabb := Models.aabb_of(probe)
		if aabb.size.x > 0.5:
			_tile = snappedf(aabb.size.x, 0.5)
		probe.free()
	return _tile


## How far the north/south doorway sits from the room's centre line (half a tile for even
## widths). Shift a room's origin.x by -door_offset(w) to put its doors on x = origin.
static func door_offset(w: int) -> float:
	var t := tile()
	return (w / 2 + 0.5) * t - w * t * 0.5


static func floor_model(dungeon: Dictionary, i: int, j: int) -> String:
	var dirt: bool = dungeon.get("floor", "stone") == "dirt"
	var variant := (i * 7 + j * 13) % 5 == 0
	if dirt:
		return KIT + ("floor_dirt_large_rocky.glb" if variant else "floor_dirt_large.glb")
	return KIT + ("floor_tile_large_rocks.glb" if variant else "floor_tile_large.glb")


## opts: entry (bool), exit (bool), side (bool: east doorway), seed (int)
static func build(room: Dictionary, origin: Vector3, parent: Node3D, dungeon: Dictionary,
		opts: Dictionary = {}) -> Dictionary:
	var t := tile()
	var w := int(room.size[0])
	var h := int(room.size[1])
	var width := w * t
	var depth := h * t
	var left := origin.x - width * 0.5
	var south := origin.z
	var north := origin.z - depth
	var node := Node3D.new()
	node.name = "Room"
	parent.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opts.get("seed", 1))

	for i in w:
		for j in h:
			var p := Vector3(left + (i + 0.5) * t, 0, south - (j + 0.5) * t)
			Models.prop(floor_model(dungeon, i, j), node, p, 0.0, 1.0, false)

	var mid_x := w / 2
	var mid_z := h / 2
	var doors := {}
	# North and south walls run along X.
	for i in w:
		var x := left + (i + 0.5) * t
		var s_door: bool = opts.get("entry", true) and i == mid_x
		var n_door: bool = opts.get("exit", true) and i == mid_x
		_wall(node, Vector3(x, 0, south), 0.0, s_door, rng)
		_wall(node, Vector3(x, 0, north), PI, n_door, rng)
		if s_door:
			doors["entry"] = Door.make(node, Vector3(x, 0, south), 0.0, t)
		if n_door:
			doors["exit"] = Door.make(node, Vector3(x, 0, north), 0.0, t)
	# East and west walls run along Z.
	for j in h:
		var z := south - (j + 0.5) * t
		var e_door: bool = opts.get("side", false) and j == mid_z
		_wall(node, Vector3(left + width, 0, z), -PI * 0.5, e_door, rng)
		_wall(node, Vector3(left, 0, z), PI * 0.5, false, rng)
		if e_door:
			doors["side"] = Door.make(node, Vector3(left + width, 0, z), PI * 0.5, t)

	# Corner pillars hide wall seams.
	for c in [Vector3(left, 0, north), Vector3(left + width, 0, north)]:
		Models.prop(KIT + "wall_pillar.glb", node, c, 0.0, 1.0, false)

	# Torches on the side walls, capped by the quality profile.
	var light_color := Db.hex_color(dungeon.get("light", "#ffb36b"))
	var max_l := Display.max_lights()
	var placed := 0
	for j in range(0, h, 2):
		if placed >= max_l:
			break
		var z := south - (j + 0.5) * t
		for side in [0, 1]:
			if placed >= max_l:
				break
			var x := left + 0.35 if side == 0 else left + width - 0.35
			var rot := PI * 0.5 if side == 0 else -PI * 0.5
			Models.prop(KIT + "torch_mounted.glb", node, Vector3(x, 0, z + t * 0.25), rot, 1.0, false)
			Lighting.torch_light(node, Vector3(x + (0.8 if side == 0 else -0.8), 2.6, z + t * 0.25), light_color)
			placed += 1

	# Decor away from the middle lane.
	for d in room.get("decor", []):
		var path: String = KIT + d + ".glb"
		if not ResourceLoader.exists(path):
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var px := origin.x + side * rng.randf_range(t * 0.6, maxf(width * 0.5 - 1.2, t * 0.6))
		var pz := south - rng.randf_range(1.5, depth - 1.5)
		Models.prop(path, node, Vector3(px, 0, pz), rng.randf() * TAU, 1.0, true)

	var spawns: Array = []
	for i in w:
		for j in h:
			spawns.append(Vector3(left + (i + 0.5) * t, 0, south - (j + 0.5) * t))
	var bounds := AABB(Vector3(left, -1, north), Vector3(width, 6, depth))
	return {"node": node, "entry_door": doors.get("entry"), "exit_door": doors.get("exit"),
		"side_door": doors.get("side"), "spawn_points": spawns, "bounds": bounds,
		"origin": origin, "width": width, "depth": depth}


static func _wall(parent: Node3D, center: Vector3, rot: float, doorway: bool, rng: RandomNumberGenerator) -> void:
	var t := tile()
	var model := "wall_doorway.glb" if doorway else ("wall_cracked.glb" if rng.randf() < 0.2 else "wall.glb")
	var w := Models.prop(KIT + model, parent, center, rot, 1.0, false)
	if doorway:
		Models.hide_meshes(w, ["wall_doorway_door"]) # the Door barrier is the lock
	# Walls between the camera and the room (south, east) are cut low so they never hide the hero.
	if is_equal_approx(rot, 0.0) or is_equal_approx(rot, -PI * 0.5):
		w.scale.y = 0.28
	if not doorway:
		var along_x := absf(sin(rot)) < 0.5
		var size := Vector3(t, 4.0, 0.8) if along_x else Vector3(0.8, 4.0, t)
		Models.add_box_collider(parent, center + Vector3(0, 2, 0), size)
	else:
		# Jambs either side of the opening.
		var along := Vector3(1, 0, 0) if absf(sin(rot)) < 0.5 else Vector3(0, 0, 1)
		var jamb := Vector3(t * 0.3, 4.0, 0.8) if along.x > 0 else Vector3(0.8, 4.0, t * 0.3)
		Models.add_box_collider(parent, center + along * (t * 0.36) + Vector3(0, 2, 0), jamb)
		Models.add_box_collider(parent, center - along * (t * 0.36) + Vector3(0, 2, 0), jamb)


## A 1-tile-wide corridor from z_from (south) to z_to (north) at x.
static func corridor(parent: Node3D, x: float, z_from: float, z_to: float, dungeon: Dictionary) -> void:
	var t := tile()
	var n := maxi(1, roundi((z_from - z_to) / t))
	for k in n:
		var z := z_from - (k + 0.5) * t
		Models.prop(floor_model(dungeon, k, 3), parent, Vector3(x, 0, z), 0.0, 1.0, false)
		Models.prop(KIT + "wall.glb", parent, Vector3(x - t * 0.5, 0, z), PI * 0.5, 1.0, false)
		Models.prop(KIT + "wall.glb", parent, Vector3(x + t * 0.5, 0, z), -PI * 0.5, 1.0, false).scale.y = 0.28
		Models.add_box_collider(parent, Vector3(x - t * 0.5, 2, z), Vector3(0.8, 4, t))
		Models.add_box_collider(parent, Vector3(x + t * 0.5, 2, z), Vector3(0.8, 4, t))


## East-going corridor (side rooms).
static func corridor_x(parent: Node3D, z: float, x_from: float, x_to: float, dungeon: Dictionary) -> void:
	var t := tile()
	var n := maxi(1, roundi((x_to - x_from) / t))
	for k in n:
		var x := x_from + (k + 0.5) * t
		Models.prop(floor_model(dungeon, k, 5), parent, Vector3(x, 0, z), 0.0, 1.0, false)
		Models.prop(KIT + "wall.glb", parent, Vector3(x, 0, z - t * 0.5), PI, 1.0, false)
		Models.prop(KIT + "wall.glb", parent, Vector3(x, 0, z + t * 0.5), 0.0, 1.0, false).scale.y = 0.28
		Models.add_box_collider(parent, Vector3(x, 2, z - t * 0.5), Vector3(t, 4, 0.8))
		Models.add_box_collider(parent, Vector3(x, 2, z + t * 0.5), Vector3(t, 4, 0.8))


class Door extends Node3D:
	var body: StaticBody3D
	var visual: Node3D
	var is_open := true

	static func make(parent: Node3D, at: Vector3, rot: float, width: float) -> Door:
		var d := Door.new()
		parent.add_child(d)
		d.global_position = at
		d.rotation.y = rot
		d.visual = Models.instance(RoomBuilder.KIT + "barrier.glb")
		d.visual.scale = Vector3(width / 4.0 * 1.2, 1.0, 1.0)
		d.add_child(d.visual)
		d.body = StaticBody3D.new()
		d.body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(width * 0.45, 4.0, 0.8)
		shape.shape = box
		shape.position.y = 2.0
		d.body.add_child(shape)
		d.add_child(d.body)
		d.set_open(true, false)
		return d

	func set_open(open: bool, animate := true) -> void:
		is_open = open
		body.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
		body.collision_layer = 0 if open else 1
		var y := -3.2 if open else 0.0
		if animate and is_inside_tree():
			var tw := create_tween()
			tw.tween_property(visual, "position:y", y, 0.35)
			Audio.sfx("door", global_position)
		else:
			visual.position.y = y
