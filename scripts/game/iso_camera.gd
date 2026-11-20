class_name IsoCamera
extends Node3D
## Fixed isometric follow camera. Portrait screens are narrow, so the FOV is horizontal
## (KEEP_WIDTH): the width always shows ~13 m and the tall screen shows more depth.

const YAW_DEG := 45.0
const PITCH_DEG := -55.0
const DISTANCE := 16.0
const FOV := 40.0
const FOLLOW := 8.0

@export var target: Node3D

var camera: Camera3D
var _shake := 0.0
var _shake_time := 0.0


func _ready() -> void:
	add_to_group("iso_camera")
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = FOV
	camera.near = 0.5
	camera.far = 120.0
	camera.current = true
	add_child(camera)
	rotation_degrees = Vector3(PITCH_DEG, YAW_DEG, 0)
	camera.position = Vector3(0, 0, DISTANCE)
	if target != null:
		global_position = target.global_position


func yaw() -> float:
	return deg_to_rad(YAW_DEG)


func snap() -> void:
	if target != null:
		global_position = target.global_position


func shake(strength: float, time: float) -> void:
	_shake = maxf(_shake, strength)
	_shake_time = maxf(_shake_time, time)


func _process(delta: float) -> void:
	if target != null and is_instance_valid(target):
		var to := target.global_position + Vector3(0, 0.8, 0)
		global_position = global_position.lerp(to, clampf(FOLLOW * delta, 0.0, 1.0))
	if _shake_time > 0.0:
		_shake_time -= delta
		camera.h_offset = randf_range(-_shake, _shake)
		camera.v_offset = randf_range(-_shake, _shake)
		if _shake_time <= 0.0:
			_shake = 0.0
			camera.h_offset = 0.0
			camera.v_offset = 0.0
