class_name Brazier
extends Node3D
## Fire bowl. Lit by a spark hit or by a lit Torch coming within REACH; a lit brazier lights an
## unlit torch that touches it. Lit, it shows a flame and an OmniLight3D and joins group
## "light_source". A puzzle source, active while lit.

signal active_changed(on: bool)

const COLOR := Color("#3d3d3d")
const FLAME := Color("#ff9a3c")
const REACH := 1.2
const BOWL_Y := 1.0
const MASK_INTERACT := 32
const MODEL := "dungeon/torch.gltf.glb"

var marker_id := ""
var lit := false

var _flame: MeshInstance3D = null
var _light: OmniLight3D = null
var _sensor: Area3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	var model := Kit.model_mesh(MODEL)
	if model != null:
		# The KayKit dungeon torch stand, its cup at BOWL_Y.
		var ab := model.get_aabb()
		var k := (BOWL_Y + 0.1) / maxf(ab.size.y, 0.01)
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = model
		mi.scale = Vector3.ONE * k
		mi.position = Vector3(0, -ab.position.y * k, 0)
		add_child(mi)
	else:
		add_child(LevelBuilder.box_mesh(Vector3(0.2, BOWL_Y - 0.15, 0.2), Vector3(0, (BOWL_Y - 0.15) * 0.5, 0), COLOR))
		var bowl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.25
		cm.height = 0.3
		bowl.mesh = cm
		bowl.position = Vector3(0, BOWL_Y, 0)
		bowl.material_override = Toon.material(COLOR)
		add_child(bowl)
	_flame = Torch.flame_mesh(0.3)
	_flame.position = Vector3(0, BOWL_Y + 0.3, 0)
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = FLAME
	_light.omni_range = 6.0
	_light.light_energy = 1.4
	_light.position = Vector3(0, BOWL_Y + 0.5, 0)
	add_child(_light)
	add_child(LevelBuilder.make_hurtbox(self, Vector3(1.0, 1.4, 1.0), Vector3(0, BOWL_Y * 0.7, 0)))
	_sensor = Area3D.new()
	_sensor.name = "TorchSensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_INTERACT
	_sensor.monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = REACH
	cs.shape = sph
	cs.position = Vector3(0, BOWL_Y, 0)
	_sensor.add_child(cs)
	add_child(_sensor)
	_show(false)
	if bool(m.get("lit", false)):
		light()


func is_active() -> bool:
	return lit


func take_hit(info: HitInfo) -> void:
	if info != null and info.element == "spark":
		light()


func light() -> void:
	if lit:
		return
	lit = true
	_show(true)
	if is_inside_tree():
		Audio.sfx("lantern_lit")  # not for one placed lit at load
	add_to_group("light_source")
	active_changed.emit(true)


func _show(on: bool) -> void:
	if _flame != null:
		_flame.visible = on
	if _light != null:
		_light.visible = on


func _physics_process(_delta: float) -> void:
	if _sensor == null:
		return
	for a in _sensor.get_overlapping_areas():
		if not (a is Torch):
			continue
		var t := a as Torch
		if t.lit and not lit:
			light()
		elif lit and not t.lit:
			t.light()
