class_name EchoDoor
extends RootTunnel
## A sealed stone door that answers only the Echo Bell (marker `echo_door`: `to` [col, row]). It
## has a twin at the far end, so the way works in both directions.

const ITEM := "echo_bell"
const GLOW := Color("#8ff2ff")

var _slab: Node3D = null


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	var here := LayoutValidator.cell_of(m)
	var there := LayoutValidator.to_cell(m)
	var a := l.world_pos(here.x, here.y, float(LevelBuilder.floor_height(l.cell_at(here.x, here.y))))
	var b := l.world_pos(there.x, there.y, float(LevelBuilder.floor_height(l.cell_at(there.x, there.y)))) if there.x >= 0 else a
	_build(b, float(m.get("facing", 0.0)))
	var twin := EchoDoor.new()
	twin.name = "Far"
	twin.marker_id = marker_id + "_far"
	twin.top_level = true
	twin._build(a, float(m.get("to_facing", 0.0)))
	add_child(twin)
	twin.position = b


func _build(leads_to: Vector3, facing: float) -> void:
	exit_pos = leads_to
	rotation.y = deg_to_rad(facing)
	add_to_group("interactable")
	add_to_group("echo_door")
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	cs.position.y = 0.7
	add_child(cs)
	var stone := Color("#7b8a96")
	var pen := MeshPen.new()
	for s: float in [-1.0, 1.0]:
		pen.box(Vector3(s * 0.85, 1.15, -0.75), Vector3(0.36, 2.3, 0.5), stone)
	pen.box(Vector3(0, 2.45, -0.75), Vector3(2.2, 0.36, 0.6), stone.lightened(0.1))
	pen.box(Vector3(0, 0.07, -0.6), Vector3(2.0, 0.14, 0.9), stone.darkened(0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	add_child(mi)
	_slab = Node3D.new()
	add_child(_slab)
	var door := MeshPen.new()
	door.box(Vector3(0, 1.15, -0.8), Vector3(1.4, 2.2, 0.2), Color("#4f5d6a"))
	# A bell cut in the slab, with two arcs of sound either side.
	door.box(Vector3(0, 1.5, -0.68), Vector3(0.3, 0.32, 0.05), GLOW)
	door.box(Vector3(0, 1.3, -0.68), Vector3(0.52, 0.12, 0.05), GLOW)
	door.box(Vector3(0, 1.17, -0.68), Vector3(0.12, 0.1, 0.05), GLOW)
	for s: float in [-1.0, 1.0]:
		door.box(Vector3(s * 0.42, 1.45, -0.68), Vector3(0.05, 0.3, 0.05), GLOW)
		door.box(Vector3(s * 0.56, 1.45, -0.68), Vector3(0.05, 0.5, 0.05), GLOW)
	var dm := MeshInstance3D.new()
	dm.mesh = door.commit(Flora.material(Color.WHITE, 0.5))
	_slab.add_child(dm)


func open_to_hero() -> bool:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	var s := level._save() if level != null else null
	return s != null and s.upgrades.has(ITEM)


func prompt() -> String:
	return "Ring the Echo Bell" if open_to_hero() else "Needs the Echo Bell"


func interact(hero: Hero) -> void:
	if not open_to_hero():
		return
	Audio.sfx("echo_bell", 0.8)
	var tw := create_tween()
	tw.tween_property(_slab, "position:y", 2.2, 0.35).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.2)
	tw.tween_property(_slab, "position:y", 0.0, 0.5)
	get_tree().create_timer(0.4, true, true).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_instance_valid(hero):
			super_interact(hero))


func super_interact(hero: Hero) -> void:
	super.interact(hero)
