class_name FollowCamera
extends Node3D
## Third-person follow camera: a SpringArm3D (collision mask camera_block) holding a Camera3D,
## following `target` with position lag. Uses CameraRig for the math; yaw convention is
## documented in camera_rig.gd (yaw 0 looks toward -Z, same as Hero.cam_yaw).

const SHOULDER_HEIGHT := 1.3
const FOLLOW_RATE := 8.0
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


func _init() -> void:
	name = "FollowCamera"
	top_level = true
	arm.name = "Arm"
	arm.collision_mask = MASK_CAMERA_BLOCK
	arm.margin = 0.2
	arm.spring_length = CameraRig.DEFAULT_DISTANCE
	add_child(arm)
	camera.name = "Camera"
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
## Outdoor levels (a heightmap) have trees there instead, which the camera sees through.
static func clear_distance(layout: LevelLayout, from: Vector3, dir: Vector3, far: float) -> float:
	if layout == null or layout.heightmap != "":
		return far
	var d := 0.0
	while d < far:
		d = minf(far, d + 0.1)
		var at := from + dir * d
		var cell := layout.cell_at(floori(at.x / layout.cell), floori(at.z / layout.cell))
		if str(cell.get("piece", "")) == "wall":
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
	var goal := target.global_position + Vector3(0.0, _focus_h, 0.0)
	if not _has_focus:
		_focus = goal
		_has_focus = true
	else:
		_focus = _focus.lerp(goal, 1.0 - exp(-FOLLOW_RATE * delta))
	global_position = _focus

	if crawling and not _was_crawling:
		_pitch_before_crawl = pitch  # captured on entry, whether or not a lock-on drives it
	var locked := _locked_target()
	if locked != null:
		var want := CameraRig.lock_yaw(target.global_position, locked.global_position)
		var w := 1.0 - exp(-LOCK_RATE * delta)
		yaw = lerp_angle(yaw, want, w)
		pitch = lerpf(pitch, LOCK_PITCH, w)
		_idle = 0.0
		_recenter_left = 0.0
	else:
		_free_look(delta)
		if crawling:
			pitch = lerpf(pitch, CRAWL_PITCH, 1.0 - exp(-CRAWL_RATE * delta))
		elif _was_crawling:
			pitch = _pitch_before_crawl
	_was_crawling = crawling

	var want_dist := CameraRig.DEFAULT_DISTANCE
	for a in _sensor.get_overlapping_areas():
		if a.is_in_group("camera_volume"):
			want_dist = float(a.get_meta("distance", want_dist))
			break
	_distance = lerpf(_distance, want_dist, 1.0 - exp(-DIST_RATE * delta))
	_aim_w = move_toward(_aim_w, 1.0 if aim else 0.0, delta / AIM_TIME)
	arm.spring_length = lerpf(_distance, AIM_DISTANCE, _aim_w)
	# Shoulder offset along the camera's right vector (yaw 0 looks -Z, so right is +X).
	arm.position = Vector3(cos(yaw), 0.0, -sin(yaw)) * AIM_SHOULDER * _aim_w

	_apply_rotation()
	target.cam_yaw = yaw


func _free_look(delta: float) -> void:
	var cam := Vector2.ZERO
	var cam_delta := Vector2.ZERO
	if target.input != null:
		cam = target.input.cam
		cam_delta = target.input.cam_delta
	var sens := float(SaveGame.setting("cam_sens", 1.0))
	var invert := bool(SaveGame.setting("cam_invert_y", false))
	var active := cam != Vector2.ZERO or cam_delta != Vector2.ZERO
	if cam != Vector2.ZERO:
		var r := CameraRig.apply_input(yaw, pitch, cam, sens, invert, delta)
		yaw = r.x
		pitch = r.y
	if cam_delta != Vector2.ZERO:
		yaw -= cam_delta.x
		pitch = CameraRig.clamp_pitch(pitch + (cam_delta.y if invert else -cam_delta.y))
	if active or aim:
		_idle = 0.0
		_recenter_left = 0.0
		return
	_idle += delta
	if _recenter_left > 0.0:
		var w := clampf(delta / _recenter_left, 0.0, 1.0)
		yaw = lerp_angle(yaw, target.facing, w)
		_recenter_left = maxf(0.0, _recenter_left - delta)
		return
	var moving := target.state == Hero.State.MOVE and target.input != null \
			and CameraRig.wants_recenter(target.input.move, target.facing, yaw)
	yaw = CameraRig.recenter_yaw(yaw, target.facing, _idle, moving, delta)


func _locked_target() -> Node3D:
	if lock_on == null or not is_instance_valid(lock_on):
		return null
	var t: Variant = lock_on.get("target")
	if t is Node3D and is_instance_valid(t as Node3D):
		return t as Node3D
	return null


func _apply_rotation() -> void:
	arm.rotation = Vector3(pitch, yaw, 0.0)
