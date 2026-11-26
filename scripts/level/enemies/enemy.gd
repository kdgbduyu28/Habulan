class_name Enemy
extends CharacterBody3D
## Base melee enemy (forest imp). State machine from EnemyBrain; steers straight at the hero
## (navmesh is Plan 2). Facing is locked during windup, which makes the lunge dodgeable.

signal windup_started
signal died

const GRAVITY := 24.0
const LAYER_ENEMY := 4
const MASK_WORLD := 1
const MASK_HERO := 2
const LUNGE_SPEED := 10.0
const KNOCK_DECAY := 12.0
const HEAD_HEIGHT := 0.7
const FIGURE_HEIGHT := 0.8
const FLASH_TIME := 0.08
const DEATH_TIME := 0.6

var kind: String = "forest_imp"
var hp: int = 1
var poise: int = 1
## The hero; set by Level.
var target: Node3D = null

var _def: Dictionary = {}
var _state := "idle"
var _state_time := 0.0
var _facing := 0.0
var _knock_vel := Vector3.ZERO
var _alive := true
var _ready_done := false

var _figure: Figure
var _hurtbox: Hurtbox
var _hitbox: Hitbox
var _shape: CollisionShape3D
var _label: Label3D
var _meshes: Array = []
var _orig_mats: Dictionary = {}
var _flashing := false


func setup(p_kind: String) -> void:
	kind = p_kind
	_def = Db.enemy(kind)
	hp = int(_def.get("hp", 1))
	poise = int(_def.get("poise", 1))
	if _ready_done:
		_build_figure()


func lock_point() -> Vector3:
	return global_position + Vector3(0, HEAD_HEIGHT, 0)


func is_alive() -> bool:
	return _alive


func state() -> String:
	return _state


func _ready() -> void:
	if _def.is_empty():
		setup(kind)
	collision_layer = LAYER_ENEMY
	collision_mask = MASK_WORLD | MASK_HERO
	_facing = rotation.y

	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 0.8
	_shape.shape = cap
	_shape.position = Vector3(0, 0.4, 0)
	add_child(_shape)

	_figure = Figure.new()
	_figure.name = "Figure"
	add_child(_figure)

	_hurtbox = Hurtbox.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.set_team("enemy")
	_hurtbox.owner_node = self
	var hs := CollisionShape3D.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.25
	hcap.height = 0.8
	hs.shape = hcap
	hs.position = Vector3(0, 0.4, 0)
	_hurtbox.add_child(hs)
	add_child(_hurtbox)

	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	_hitbox.set_team("enemy")
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.8, 1.0)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.5, -1.0)
	add_child(_hitbox)

	_label = Label3D.new()
	_label.name = "Alert"
	_label.text = "!"
	_label.modulate = Color(0.9, 0.1, 0.1)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 96
	_label.pixel_size = 0.01
	_label.position = Vector3(0, 1.3, 0)
	_label.visible = false
	add_child(_label)

	_build_figure()
	add_to_group("lockable")
	_ready_done = true


func _build_figure() -> void:
	var color := Color.html(str(_def.get("color", "#4f7a3a")))
	_figure.setup(color, FIGURE_HEIGHT)
	var body := _figure.body()
	var head_y := 0.7 + Figure.HEAD_RADIUS - 0.08
	for side: float in [-1.0, 1.0]:
		var ear := CylinderMesh.new()
		ear.top_radius = 0.0
		ear.bottom_radius = 0.07
		ear.height = 0.22
		var mi := MeshInstance3D.new()
		mi.mesh = ear
		mi.material_override = Toon.material(color)
		mi.position = Vector3(0.25 * side, head_y + 0.2, 0)
		# Tip tilts outward: +Z rotation moves +Y toward -X.
		mi.rotation = Vector3(0, 0, deg_to_rad(-55.0 * side))
		body.add_child(mi)
	_meshes.clear()
	_orig_mats.clear()
	for c in body.get_children():
		if c is MeshInstance3D:
			_meshes.append(c)
			_orig_mats[c] = (c as MeshInstance3D).material_override
	_flashing = false


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	_state_time += delta
	var dist := 999.0
	if target != null and is_instance_valid(target):
		dist = _flat_dist(target.global_position)
	var seen := _state == "idle" and _can_see()
	var next := EnemyBrain.decide(_state, dist, _state_time, _def, seen)
	if next != _state:
		_enter(next)
	_move(delta)
	_update_flash()


func _flat_dist(p: Vector3) -> float:
	var d := p - global_position
	d.y = 0.0
	return d.length()


func _can_see() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if _flat_dist(target.global_position) > float(_def.get("aggro", 10.0)):
		return false
	var from := global_position + Vector3(0, HEAD_HEIGHT, 0)
	var to := target.global_position + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _face_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	var d := target.global_position - global_position
	d.y = 0.0
	if d.length() < 0.01:
		return
	_facing = atan2(-d.x, -d.z)
	rotation.y = _facing


func _forward() -> Vector3:
	return Vector3(-sin(_facing), 0.0, -cos(_facing))


func _enter(next: String) -> void:
	var prev := _state
	_state = next
	_state_time = 0.0
	if prev == "windup":
		_set_telegraph(false)
	match next:
		"windup":
			_face_target()  # locked from here until the lunge ends
			_set_telegraph(true)
			windup_started.emit()
		"attack":
			var info := HitInfo.new()
			info.damage_q = int(_def.get("damage_q", 1))
			info.damage = 0
			info.stagger = 0
			info.knock = _forward() * 4.0
			info.from_pos = global_position
			info.team = "enemy"
			_hitbox.fire(info, EnemyBrain.ATTACK_TIME)
		"stagger":
			_hitbox.cancel()
			_set_telegraph(false)
		"dead":
			_hitbox.cancel()
			_set_telegraph(false)


func _move(delta: float) -> void:
	var v := velocity
	if not is_on_floor():
		v.y -= GRAVITY * delta
	else:
		v.y = 0.0
	var horiz := Vector3.ZERO
	match _state:
		"chase":
			_face_target()
			horiz = _forward() * float(_def.get("speed", 3.5))
		"attack":
			horiz = _forward() * LUNGE_SPEED
	_knock_vel = _knock_vel.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
	if _state != "attack":
		horiz += _knock_vel
	v.x = horiz.x
	v.z = horiz.z
	velocity = v
	move_and_slide()


func take_hit(info: HitInfo) -> void:
	if not _alive:
		return
	hp -= info.damage
	poise -= info.stagger
	var k := info.knock
	k.y = 0.0
	_knock_vel = k
	if hp <= 0:
		_die()
		return
	if poise <= 0:
		poise = int(_def.get("poise", 1))
		_enter("stagger")


func _die() -> void:
	_alive = false
	_enter("dead")
	remove_from_group("lockable")
	_hurtbox.set_deferred("monitorable", false)
	_hurtbox.set_deferred("collision_layer", 0)
	_hitbox.set_deferred("monitoring", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	velocity = Vector3.ZERO
	_restore_materials()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_figure, "position:y", -0.8, DEATH_TIME)
	tw.tween_property(_figure, "scale", Vector3.ONE * 0.2, DEATH_TIME)
	tw.chain().tween_callback(_finish_death)


func _finish_death() -> void:
	died.emit()
	queue_free()


# --- telegraph -------------------------------------------------------------

func _set_telegraph(on: bool) -> void:
	_label.visible = on
	_figure.rotation.x = deg_to_rad(15.0) if on else 0.0  # +X tips the head toward +Z (back)
	if not on:
		_restore_materials()


## Two white flashes of FLASH_TIME each, at the start of windup.
func _update_flash() -> void:
	var t := _state_time
	var want := _state == "windup" and (t < FLASH_TIME or (t >= 2.0 * FLASH_TIME and t < 3.0 * FLASH_TIME))
	if want == _flashing:
		return
	_flashing = want
	if want:
		var white := Toon.material(Color.WHITE, true, Color.WHITE)
		for m in _meshes:
			(m as MeshInstance3D).material_override = white
	else:
		_restore_materials()


func _restore_materials() -> void:
	_flashing = false
	for m in _meshes:
		if is_instance_valid(m):
			(m as MeshInstance3D).material_override = _orig_mats.get(m)
