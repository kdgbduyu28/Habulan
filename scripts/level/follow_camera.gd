class_name FollowCamera
extends Node3D
## Third-person follow camera: a SpringArm3D (collision mask camera_block) holding a Camera3D,
## following `target` with position lag. Uses CameraRig for the math; yaw convention is
## documented in camera_rig.gd (yaw 0 looks toward -Z, same as Hero.cam_yaw).

const SHOULDER_HEIGHT := 1.3
## The view keeps up sideways, and takes hops and steps more calmly.
const FOLLOW_RATE := 11.0
const FOLLOW_RATE_Y := 5.0
const MAX_LAG_Y := 1.3
## Metres the view runs ahead of a moving hero, per m/s.
const LOOK_AHEAD := 0.09
const AHEAD_RATE := 2.5
## Looking about while locked on: how far the view may be pushed off the target, and how long it
## stays there.
const LOCK_LOOK := 0.7
const LOCK_LOOK_HOLD := 0.5
const LOCK_EASE := 0.35
const STICK_RATE := 14.0
const TOUCH_RATE := 28.0
const FOV := 75.0
const FOV_SPRINT := 9.0
const FOV_AIM := -8.0
const FOV_RATE := 4.0
const LOCK_PITCH := deg_to_rad(-15.0)
const LOCK_RATE := 6.0
const DIST_RATE := 5.0
const RECENTER_TIME := 0.25
const CRAWL_FOCUS_HEIGHT := 0.5
const CRAWL_PITCH := deg_to_rad(-8.0)
const CRAWL_RATE := 5.0
const MASK_CAMERA_BLOCK := 64
const MASK_INTERACT := 32
const AIM_DISTANCE := 2.2
const AIM_SHOULDER := 0.6
const AIM_TIME := 0.15

var target: Hero = null
var yaw := 0.0
var pitch := deg_to_rad(-15.0)  # low enough that the sky and the way ahead show
## LockOn node (Task 9). Untyped so this parses before it exists; needs a `target` property.
var lock_on: Node = null
## Aim mode (Level sets it from Hero.is_aiming()): close over the right shoulder, no recenter,
## and the hero turns with the camera yaw.
var aim := false

var arm: SpringArm3D = SpringArm3D.new()
var camera: Camera3D = Camera3D.new()

var _idle := 0.0
var _distance := CameraRig.DEFAULT_DISTANCE
var _focus := Vector3.ZERO
var _has_focus := false
var _recenter_left := 0.0
var _focus_h := SHOULDER_HEIGHT
var _was_crawling := false
var _pitch_before_crawl := 0.0
var _sensor: Area3D = Area3D.new()
var _aim_w := 0.0
var _ahead := Vector3.ZERO
var _lock_w := 0.0
var _lock_shift := Vector3.ZERO
var _lock_off := Vector2.ZERO
var _last_lock: Node3D = null
var _stick := Vector2.ZERO
var _drag := Vector2.ZERO
var _recenter_ramp := 0.0
## The arm's length before the aim zoom, eased round obstacles.
var _reach := CameraRig.DEFAULT_DISTANCE
var _teleported := true


func _init() -> void:
	name = "FollowCamera"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	arm.name = "Arm"
	arm.collision_mask = MASK_CAMERA_BLOCK
	arm.margin = 0.2
	arm.spring_length = CameraRig.DEFAULT_DISTANCE
	add_child(arm)
	camera.name = "Camera"
	camera.fov = FOV
	arm.add_child(camera)
	_sensor.name = "VolumeSensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_INTERACT
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.2
	cs.shape = sph
	_sensor.add_child(cs)
	add_child(_sensor)


func _ready() -> void:
	camera.current = true
	_apply_rotation()


## Drops the lagged focus so the next physics frame re-snaps onto the hero (teleports).
func snap() -> void:
	_has_focus = false
	_teleported = true
	_ahead = Vector3.ZERO
	_lock_shift = Vector3.ZERO
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		target.reset_physics_interpolation()


## Stands behind the hero right now, without waiting for a physics frame: an opening dialogue
## pauses the tree before the first one. `layout` is asked for walls, since the arm can't feel
## them until physics has run.
func place(layout: LevelLayout = null) -> void:
	snap()
	if target == null or not is_instance_valid(target) or not target.is_inside_tree() or not is_inside_tree():
		return
	global_position = target.global_position + Vector3(0.0, _focus_h, 0.0)
	_apply_rotation()
	camera.position = Vector3(0.0, 0.0, clear_distance(layout, global_position, arm.basis.z, arm.spring_length))


## How far from `from` along `dir` the camera can go, up to `far`, before it enters a wall cell.
## Outdoor levels (a heightmap) mostly have trees there instead, which the camera sees through:
## only their bare rocks count.
static func clear_distance(layout: LevelLayout, from: Vector3, dir: Vector3, far: float) -> float:
	if layout == null:
		return far
	var d := 0.0
	while d < far:
		d = minf(far, d + 0.1)
		var at := from + dir * d
		var col := floori(at.x / layout.cell)
		var row := floori(at.z / layout.cell)
		if str(layout.cell_at(col, row).get("piece", "")) == "wall" \
				and (layout.heightmap == "" or LevelBuilder.is_rock_wall(layout, col, row)):
			return maxf(0.3, d - 0.3)
	return far


## Snaps behind the hero over RECENTER_TIME. LockOn calls this when nothing gets locked.
func recenter_now() -> void:
	_recenter_left = RECENTER_TIME


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var crawling := target.is_crawling()
	_focus_h = lerpf(
		_focus_h, CRAWL_FOCUS_HEIGHT if crawling else SHOULDER_HEIGHT,
		1.0 - exp(-CRAWL_RATE * delta)
	)
	var locked := _locked_target()
	_move_focus(locked, delta)

	if crawling and not _was_crawling:
		_pitch_before_crawl = pitch  # captured on entry, whether or not a lock-on drives it
	if locked != null:
		_track_lock(locked, delta)
	else:
		_free_look(delta)
		if crawling:
			pitch = lerpf(pitch, CRAWL_PITCH, 1.0 - exp(-CRAWL_RATE * delta))
		elif _was_crawling:
			pitch = _pitch_before_crawl
	_was_crawling = crawling

	var want_dist := CameraRig.DEFAULT_DISTANCE * clampf(float(SaveGame.setting("cam_distance", 1.0)), 0.7, 1.4)
	if locked != null:  # step back as the two move apart
		want_dist += clampf(target.global_position.distance_to(locked.global_position) - 4.0, 0.0, 6.0) * 0.25
	for a in _sensor.get_overlapping_areas():
		if a.is_in_group("camera_volume"):
			want_dist = float(a.get_meta("distance", want_dist))
			break
	_distance = lerpf(_distance, want_dist, 1.0 - exp(-DIST_RATE * delta))
	_aim_w = move_toward(_aim_w, 1.0 if aim else 0.0, delta / AIM_TIME)
	_reach = CameraRig.ease_arm(_reach, arm.get_hit_length() if not _teleported else _distance, _distance, delta)
	arm.spring_length = lerpf(_reach, minf(AIM_DISTANCE, _reach), _aim_w)
	# Shoulder offset along the camera's right vector (yaw 0 looks -Z, so right is +X).
	arm.position = Vector3(cos(yaw), 0.0, -sin(yaw)) * AIM_SHOULDER * _aim_w

	_apply_rotation()
	target.cam_yaw = yaw
	_tick_fov(delta)
	if _teleported:
		_teleported = false
		reset_physics_interpolation()


## The point the view turns about: the hero, a little ahead of where they are going, and part of
## the way to a locked target.
func _move_focus(locked: Node3D, delta: float) -> void:
	var goal := target.global_position + Vector3(0.0, _focus_h, 0.0)
	var flat := Vector3(target.velocity.x, 0.0, target.velocity.z)
	var ahead := flat * LOOK_AHEAD if locked == null and not aim else Vector3.ZERO
	_ahead = _ahead.lerp(ahead, 1.0 - exp(-AHEAD_RATE * delta))
	var shift := Vector3.ZERO
	if locked != null:
		shift = CameraRig.lock_shift(target.global_position, locked.global_position)
	_lock_shift = _lock_shift.lerp(shift, 1.0 - exp(-4.0 * delta))
	if not _has_focus:
		_focus = goal
		_has_focus = true
	else:
		var w := 1.0 - exp(-FOLLOW_RATE * delta)
		_focus.x = lerpf(_focus.x, goal.x, w)
		_focus.z = lerpf(_focus.z, goal.z, w)
		_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-FOLLOW_RATE_Y * delta))
		_focus.y = clampf(_focus.y, goal.y - MAX_LAG_Y, goal.y + MAX_LAG_Y)
	global_position = _focus + _ahead + _lock_shift


## Turns toward the target, easing in when the lock is new. The look controls push the view
## aside for a moment instead of doing nothing.
func _track_lock(locked: Node3D, delta: float) -> void:
	if locked != _last_lock:
		_last_lock = locked
		_lock_w = 0.0
	_lock_w = move_toward(_lock_w, 1.0, delta / LOCK_EASE)
	var look := _look_input(delta)
	if look != Vector2.ZERO:
		_idle = 0.0
		_lock_off.x = clampf(_lock_off.x + look.x, -LOCK_LOOK, LOCK_LOOK)
		_lock_off.y = clampf(_lock_off.y + look.y, -LOCK_LOOK * 0.5, LOCK_LOOK * 0.5)
	else:
		_idle += delta
		if _idle > LOCK_LOOK_HOLD:
			_lock_off = _lock_off.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
	var d := locked.global_position - target.global_position
	var rise := atan2(d.y, maxf(Vector2(d.x, d.z).length(), 1.0))
	var w := (1.0 - exp(-LOCK_RATE * delta)) * _lock_w
	yaw = lerp_angle(yaw, CameraRig.lock_yaw(target.global_position, locked.global_position) + _lock_off.x, w)
	pitch = CameraRig.clamp_pitch(lerpf(pitch, LOCK_PITCH + rise * 0.4 + _lock_off.y, w))
	_recenter_left = 0.0


## This frame's turn (yaw, pitch) from the stick, mouse and touch, sensitivity and invert applied.
func _look_input(delta: float) -> Vector2:
	if target.input == null:
		_stick = Vector2.ZERO
		_drag = Vector2.ZERO
		return Vector2.ZERO
	var invert := bool(SaveGame.setting("cam_invert_y", false))
	var out := Vector2.ZERO
	_stick = _stick.lerp(CameraRig.stick_curve(target.input.cam), 1.0 - exp(-STICK_RATE * delta))
	if target.input.cam == Vector2.ZERO and _stick.length() < 0.02:
		_stick = Vector2.ZERO
	if _stick != Vector2.ZERO:
		var k := CameraRig.BASE_SPEED * float(SaveGame.setting("cam_sens", 1.0)) * delta
		out += Vector2(-_stick.x, _stick.y if invert else -_stick.y) * k
	var drag := target.input.cam_delta
	if target.input.touching:  # a finger is jumpy: glide to where it points
		_drag += drag
		drag = _drag * (1.0 - exp(-TOUCH_RATE * delta))
		_drag -= drag
		if _drag.length() < 0.0005:
			_drag = Vector2.ZERO
	else:
		_drag = Vector2.ZERO
	return out + Vector2(-drag.x, drag.y if invert else -drag.y)


func _tick_fov(delta: float) -> void:
	var want := FOV + FOV_AIM * _aim_w
	if target.sprinting and bool(SaveGame.setting("shake", true)):
		want += FOV_SPRINT
	camera.fov = lerpf(camera.fov, want, 1.0 - exp(-FOV_RATE * delta))


func _free_look(delta: float) -> void:
	_last_lock = null
	_lock_off = Vector2.ZERO
	var look := _look_input(delta)
	yaw += look.x
	pitch = CameraRig.clamp_pitch(pitch + look.y)
	if look != Vector2.ZERO or aim:
		_idle = 0.0
		_recenter_left = 0.0
		_recenter_ramp = 0.0
		return
	_idle += delta
	if _recenter_left > 0.0:
		var w := clampf(delta / _recenter_left, 0.0, 1.0)
		yaw = lerp_angle(yaw, target.facing, w)
		_recenter_left = maxf(0.0, _recenter_left - delta)
		return
	var moving := target.state == Hero.State.MOVE and target.input != null \
			and CameraRig.wants_recenter(target.input.move, target.facing, yaw)
	moving = moving and bool(SaveGame.setting("cam_recenter", true))
	_recenter_ramp = move_toward(_recenter_ramp, 1.0 if moving and _idle >= CameraRig.RECENTER_AFTER else 0.0, delta / 0.8)
	yaw = CameraRig.recenter_yaw(yaw, target.facing, _idle, moving, delta * _recenter_ramp)


func _locked_target() -> Node3D:
	if lock_on == null or not is_instance_valid(lock_on):
		return null
	var t: Variant = lock_on.get("target")
	if is_instance_valid(t) and t is Node3D:  # in this order: `is` on a freed one is an error
		return t as Node3D
	return null


func _apply_rotation() -> void:
	arm.rotation = Vector3(pitch, yaw, 0.0)
