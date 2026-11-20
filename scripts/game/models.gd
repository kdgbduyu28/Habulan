class_name Models
extends RefCounted
## Helpers for KayKit models: instancing, hiding props, tinting, looping animations.

const TINT_SHADER := preload("res://assets/shaders/tint.gdshader")
const LOOPING := ["Idle", "Idle_Combat", "2H_Melee_Idle", "Unarmed_Idle", "Walking_A", "Running_A",
	"Sit_Floor_Idle", "Spellcasting", "2H_Melee_Attack_Spinning", "Skeletons_Inactive_Floor_Pose"]

static var _scenes: Dictionary = {}
static var _looped: Dictionary = {}


static func instance(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene: PackedScene = _scenes[path]
	return scene.instantiate() as Node3D if scene != null else Node3D.new()


static func meshes(root: Node) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false)


static func hide_meshes(root: Node, names: Array) -> void:
	for m in meshes(root):
		if m.name in names:
			m.visible = false


static func anim_player(root: Node) -> AnimationPlayer:
	var found := root.find_children("*", "AnimationPlayer", true, false)
	return found[0] if not found.is_empty() else null


## Marks locomotion/idle clips as looping (glTF imports them as one-shot).
static func loop_animations(player: AnimationPlayer) -> void:
	if player == null:
		return
	for name in LOOPING:
		if player.has_animation(name):
			var a := player.get_animation(name)
			if not _looped.has(a.get_instance_id()):
				a.loop_mode = Animation.LOOP_LINEAR
				_looped[a.get_instance_id()] = true


## One ShaderMaterial for the whole model (KayKit characters share one texture), so the
## caller can flash it on hit. Returns the material.
static func apply_tint(root: Node, tint: Color, glow := 0.0, glow_color := Color.WHITE) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TINT_SHADER
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("emission_boost", glow)
	mat.set_shader_parameter("emission_color", glow_color)
	var tex_set := false
	for m in meshes(root):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		if not tex_set:
			var src := mi.get_active_material(0)
			if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
				mat.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
				tex_set = true
		mi.material_override = mat
	return mat


static func set_shadows(root: Node, on: bool) -> void:
	for m in meshes(root):
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Static props: instance at `pos` (local to `parent`), and give a simple box collider sized
## from the mesh AABB.
static func prop(path: String, parent: Node3D, pos: Vector3, rot_y := 0.0, scale := 1.0,
		collide := true) -> Node3D:
	var n := instance(path)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	if collide and n.is_inside_tree():
		var aabb := aabb_of(n)
		if aabb.size.x > 0.2 and aabb.size.z > 0.2:
			add_box_collider(parent, aabb.get_center(), Vector3(aabb.size.x * 0.85,
				maxf(aabb.size.y, 1.0), aabb.size.z * 0.85))
	return n


## An invisible world-layer box (walls, props, map edges).
static func add_box_collider(parent: Node3D, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = center
	return body


## World-space AABB of every mesh under root (root must be in the tree for world space).
static func aabb_of(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in meshes(root):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else mi.transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out
