class_name LockOn
extends Node3D
## Lock-on controller. Candidates are nodes in group "lockable" implementing
## lock_point() -> Vector3 and is_alive() -> bool (optionally is_weak_exposed() -> bool, and a
## no-argument signal windup_started). Level calls toggle()/next(); this node never reads Input.
## Keeps hero.lock_target in sync with `target`.

signal changed(target)

const MASK_WORLD := 1
const AUTO_LOCK_RADIUS := 6.0
const RETICLE_SIZE := 64
## Seconds after a dodge before touch auto-lock may grab a target again.
const DODGE_FREE_TIME := 2.0

var target: Node3D = null
## Set by Level/TouchControls while a touch session is active.
var touch_active := false

var _hero: Node3D = null
var _camera: Node = null
var _occluded_for := 0.0
var _dodge_free := 0.0
var _connected: Dictionary = {}
var _reticle: Sprite3D = Sprite3D.new()


func _init() -> void:
	name = "LockOn"
	_reticle.name = "Reticle"
	_reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_reticle.top_level = true
	_reticle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_reticle.no_depth_test = true
	_reticle.shaded = false
	_reticle.pixel_size = 0.012
	_reticle.texture = _make_ring()
	_reticle.visible = false
	add_child(_reticle)


func setup(hero: Node3D, camera: Node) -> void:
	_hero = hero
	_camera = camera
	if camera != null and "lock_on" in camera:
		camera.set("lock_on", self)
	if hero != null and hero.has_signal("dodged") and not hero.is_connected("dodged", _on_hero_dodged):
		hero.connect("dodged", _on_hero_dodged)


func toggle() -> void:
	if target != null:
		_set_target(null)
		return
	if _hero == null or not is_instance_valid(_hero):
		return
	var cands := _candidates()
	var idx := Targeting.pick(_hero.global_position, _hero_forward(), cands[0])
	if idx == -1:
		if _camera != null and _camera.has_method("recenter_now"):
			_camera.call("recenter_now")
		return
	_set_target(cands[1][idx])


## Drops the current lock without recentering (touch swipe-off, "lock_release").
func release() -> void:
	if target != null:
		_set_target(null)


## A dodge lets go of the target, so the player can turn and get away.
func _on_hero_dodged() -> void:
	_dodge_free = DODGE_FREE_TIME
	release()


func next() -> void:
	if target == null or _hero == null:
		return
	var cands := _candidates()
	var cur: int = (cands[1] as Array).find(target)
	var idx := Targeting.cycle(_hero.global_position, _cam_right(), cands[0], cur)
	if idx >= 0 and idx < (cands[1] as Array).size():
		_set_target(cands[1][idx])


func _physics_process(delta: float) -> void:
	if _hero == null or not is_instance_valid(_hero):
		return
	_dodge_free = maxf(0.0, _dodge_free - delta)
	_scan_new_lockables()
	if target != null:
		if not is_instance_valid(target):
			_set_target(null)
		else:
			var dist := _hero.global_position.distance_to(_lock_point(target))
			if _is_occluded(target):
				_occluded_for += delta
			else:
				_occluded_for = 0.0
			if not target.is_in_group("lockable") or Targeting.should_break(dist, _alive(target), _occluded_for):
				_set_target(null)
	if target != null:
		_reticle.global_position = _lock_point(target)
		_reticle.visible = true
	else:
		_reticle.visible = false


func _set_target(t: Node3D) -> void:
	target = t
	_occluded_for = 0.0
	if _hero != null and is_instance_valid(_hero):
		_hero.set("lock_target", t)
	_reticle.visible = t != null
	changed.emit(t)


## Returns [candidate dicts, matching nodes].
func _candidates() -> Array:
	var dicts: Array = []
	var nodes: Array = []
	for n in get_tree().get_nodes_in_group("lockable"):
		if not (n is Node3D) or not n.has_method("lock_point"):
			continue
		var weak := n.has_method("is_weak_exposed") and bool(n.call("is_weak_exposed"))
		var is_obj := n.has_method("is_object") and bool(n.call("is_object"))
		dicts.append({
			"pos": n.call("lock_point"),
			"alive": _alive(n),
			"visible": not _is_occluded(n),
			"weak": weak,
			"object": is_obj,
		})
		nodes.append(n)
	return [dicts, nodes]


func _alive(n: Node) -> bool:
	return n.has_method("is_alive") and bool(n.call("is_alive"))


func _lock_point(n: Node3D) -> Vector3:
	return n.call("lock_point") if n.has_method("lock_point") else n.global_position


func _cam3d() -> Camera3D:
	if _camera is Camera3D:
		return _camera as Camera3D
	if _camera != null:
		var c: Variant = _camera.get("camera")
		if c is Camera3D:
			return c as Camera3D
	return get_viewport().get_camera_3d()


func _cam_right() -> Vector3:
	var cam := _cam3d()
	return cam.global_transform.basis.x if cam != null else Vector3.RIGHT


func _hero_forward() -> Vector3:
	var yaw := float(_hero.get("facing")) if "facing" in _hero else _hero.global_rotation.y
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _is_occluded(n: Node3D) -> bool:
	var cam := _cam3d()
	if cam == null or not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(
		cam.global_position, _lock_point(n), MASK_WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Connects windup_started on every lockable or enemy node (a hidden wisp is an enemy but not
## lockable until it is lit), once each. _on_windup ignores nodes that are not lockable then.
func _scan_new_lockables() -> void:
	var tree := get_tree()
	for group in ["lockable", "enemies"]:
		for n in tree.get_nodes_in_group(group):
			var id := n.get_instance_id()
			if _connected.has(id):
				continue
			_connected[id] = true
			if n.has_signal("windup_started"):
				n.connect("windup_started", _on_windup.bind(n))


func _on_windup(n: Node) -> void:
	if target != null or not touch_active or _hero == null or _dodge_free > 0.0:
		return
	if not _auto_lock_enabled() or not is_instance_valid(n) or not (n is Node3D):
		return
	var node := n as Node3D
	if not node.is_in_group("lockable") or not _alive(node) or _is_occluded(node):
		return
	if _hero.global_position.distance_to(_lock_point(node)) > AUTO_LOCK_RADIUS:
		return
	_set_target(node)


func _auto_lock_enabled() -> bool:
	return bool(SaveGame.setting("touch_auto_lock", true))


static func _make_ring() -> ImageTexture:
	var img := Image.create(RETICLE_SIZE, RETICLE_SIZE, false, Image.FORMAT_RGBA8)
	var c := (RETICLE_SIZE - 1) / 2.0
	var outer := RETICLE_SIZE / 2.0 - 1.0
	var inner := outer - 5.0
	for y in RETICLE_SIZE:
		for x in RETICLE_SIZE:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(minf(d - inner, outer - d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.3, a))
	return ImageTexture.create_from_image(img)
