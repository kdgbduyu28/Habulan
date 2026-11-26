extends GutTest
## LevelBuilder: layout dict -> node tree of placeholder pieces.

var _roots: Array[Node] = []


func after_each() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()


func _dict() -> Dictionary:
	return {
		"id": "t", "name": "T", "cell": 2.0, "kill_y": -10.0,
		"legend": {
			"#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
			"H": {"piece": "ladder", "dir": "n", "h": 2}, " ": null,
		},
		"grid": ["#####", "#.^.#", "#.H.#", "#####"],
		"markers": [
			{"id": "start", "type": "start", "at": [1, 1], "facing": 0},
			{"id": "blk1", "type": "block", "weight": "heavy", "at": [1, 2]},
			{"id": "cp1", "type": "checkpoint", "at": [3, 1]},
			{"id": "exit", "type": "exit", "at": [3, 2]},
		],
		"links": [],
	}


func _build(l: LevelLayout) -> Node3D:
	var root := LevelBuilder.build(l)
	_roots.append(root)
	return root


func test_builds_geometry_and_markers() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	assert_eq(root.name, &"t")
	var geo := root.get_node("Geometry")
	assert_not_null(geo)
	var walls := 0
	for child in geo.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("wall"):
			walls += (child as MultiMeshInstance3D).multimesh.instance_count
	var expected := 0
	for r in l.depth:
		for c in l.width:
			if l.cell_at(c, r).get("piece", "") == "wall":
				expected += 1
	assert_eq(walls, expected)
	var start := root.get_node("Markers/start") as Marker3D
	assert_eq(start.position, l.world_pos(1, 1))


func test_floor_collision_per_cell() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	var body := root.get_node("Geometry/FloorBody") as StaticBody3D
	var floors := 0
	for r in l.depth:
		for c in l.width:
			if l.cell_at(c, r).get("piece", "") == "floor":
				floors += 1
	var shapes := 0
	for child in body.get_children():
		if child is CollisionShape3D:
			shapes += 1
	assert_eq(shapes, floors)
	assert_eq(body.collision_layer, 1 | 64)


func test_ladder_area_has_top() -> void:
	var root := _build(LevelLayout.parse(_dict()))
	var ladder := root.get_node("Geometry/Ladder")
	assert_true(ladder.is_in_group("ladder"))
	assert_eq(float(ladder.get_meta("top_y")), 2.0)


func test_block_marker_creates_pushable() -> void:
	var root := _build(LevelLayout.parse(_dict()))
	var blk := root.get_node("Objects/blk1")
	assert_true(blk is PushableBlock)
	assert_eq((blk as PushableBlock).weight, "heavy")
	assert_eq(blk.get_meta("weight"), "heavy")
	assert_true(root.get_node("Objects/cp1") is Checkpoint)
	assert_true(root.get_node("Objects/exit") is LevelExit)


func test_heavy_block_refuses_without_strength() -> void:
	var l := LevelLayout.parse(_dict())
	var root := _build(l)
	var blk := root.get_node("Objects/blk1") as PushableBlock
	var before := blk.position
	assert_false(blk.try_push(Vector3i(1, 0, 0), false, l))
	assert_eq(blk.position, before)
