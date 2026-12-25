class_name ShadowDouble
extends Enemy
## One of the Aswang's shadow doubles (phases 2 and 3). It looks the same but has 1 hp: any hit
## dispels it with a puff (no damage number, nothing else visible). The boss drives it through
## mirror(state): it holds the boss's position rotated `offset_angle` round the arena centre
## while stalking and screeching (the same red flash and label), dives at the hero from there
## for damage_q 2, and lands where its dive ends. It has no floor shadow, casts none, and is
## never in "lockable"; Teks's reveal and a spark do nothing to it.

const DOUBLE_DAMAGE_Q := 2
const PUFF_TIME := 0.35

var boss: Aswang = null
var offset_angle := 0.0
var dive_target := Vector3.ZERO

var _screech: Label3D = null


func _ready() -> void:
	super._ready()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	hp = 1
	max_hp = 1
	poise = 1
	max_poise = 1
	remove_from_group("lockable")
	add_to_group("shadow_double")
	_screech = Label3D.new()
	if UiKit.font() != null:
		_screech.font = UiKit.font()
	_screech.name = "Screech"
	_screech.text = "SCREECH"
	_screech.modulate = Aswang.SCREECH_COLOR
	_screech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_screech.no_depth_test = true
	_screech.font_size = 64
	_screech.outline_size = 12
	_screech.pixel_size = 0.01
	_screech.position = Vector3(0, 2.1, 0)
	_screech.visible = false
	add_child(_screech)
	for mi in find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _uses_nav() -> bool:
	return false


func _needs_sight() -> bool:
	return false


func _build_hitbox() -> void:
	var bs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.4, 1.4)
	bs.shape = box
	_hitbox.add_child(bs)
	_hitbox.position = Vector3(0, 0.6, 0)


## The same AswangLook as the boss (EnemyLook.for_kind on its "aswang" definition).
func _figure_height() -> float:
	return 2.0


## The boss decides; a double only follows (mirror).
func _decide(_dist: float, _seen: bool) -> String:
	return _state


## Follows the boss into `s` (douse / summon / stagger read as stalking for a double).
func mirror(s: String) -> void:
	if not _alive:
		return
	var mine := s
	if s == "douse" or s == "summon_doubles" or s == "stagger":
		mine = "stalk"
	if mine != _state:
		_enter(mine)


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as AswangLook
	if lk != null:
		lk.spread(next == "screech" or next == "dive")
		lk.tell(next == "screech")
	match next:
		"screech":
			_flash(true)
			dive_target = _target_ground()
			_face_target()
		"dive":
			_flash(false)
			_face_dir(dive_target - global_position)
			var info := HitInfo.new()
			info.source = "double"
			info.damage_q = DOUBLE_DAMAGE_Q
			info.damage = 0
			info.knock = (dive_target - global_position).normalized() * 4.0
			info.from_pos = global_position
			info.team = "enemy"
			info.attacker = self
			_hitbox.fire(info, AswangBrain.DIVE_MAX)
		_:
			_flash(false)
			if _hitbox != null and next != "dive":
				_hitbox.cancel()


func _flash(on: bool) -> void:
	if _screech != null:
		_screech.visible = on
	if on:
		var red := Toon.material(Aswang.SCREECH_COLOR, true, Aswang.SCREECH_COLOR)
		for m in _meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).material_override = red
	else:
		_restore_materials()


func _target_ground() -> Vector3:
	var floor_y := boss.home.y if boss != null and is_instance_valid(boss) else global_position.y
	if target == null or not is_instance_valid(target):
		return Vector3(global_position.x, floor_y, global_position.z)
	var p := target.global_position
	return Vector3(p.x, floor_y, p.z)


## Teks's reveal does nothing to a double.
func reveal(_seconds: float) -> void:
	pass


## Any hit dispels it: no damage number, no other effect.
func take_hit(_info: HitInfo) -> void:
	dispel()


## Gone in a puff.
func dispel() -> void:
	if not _alive:
		return
	hp = 0
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.4
	sm.height = 0.8
	puff.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.1, 0.15, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material_override = mat
	puff.position = Vector3(0, 0.6, 0)
	add_child(puff)
	if is_inside_tree():
		var tw := puff.create_tween()
		tw.tween_property(puff, "scale", Vector3.ONE * 2.5, PUFF_TIME)
	_die()


func _move(delta: float) -> void:
	if boss == null or not is_instance_valid(boss):
		dispel()
		return
	var p := global_position
	match _state:
		"stalk", "screech", "idle":
			var spot := boss.home + (boss.global_position - boss.home).rotated(Vector3.UP, offset_angle)
			p = p.move_toward(spot, Aswang.DIVE_SPEED * delta)
			_face_target()
		"dive":
			p = p.move_toward(dive_target, Aswang.DIVE_SPEED * delta)
		"recover":
			p.y = move_toward(p.y, boss.home.y, Aswang.CLIMB_SPEED * 1.5 * delta)
	_knock_vel = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = p
	reset_physics_interpolation()
