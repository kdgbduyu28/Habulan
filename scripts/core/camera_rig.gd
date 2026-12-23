class_name CameraRig
extends RefCounted
## Pure follow-camera math.
##
## YAW CONVENTION (one, everywhere): yaw is a rotation about +Y in radians, the same as
## Node3D.rotation.y and Hero.facing. Yaw 0 looks toward -Z; positive yaw turns toward -X.
## It is the same value HeroMotion.camera_relative() takes as cam_yaw.
## The camera "sits behind the hero" when camera yaw == hero facing yaw (both look the same way),
## so recentering targets hero_yaw itself, not hero_yaw + PI.
## PITCH: rotation about X; negative looks down, positive looks up.

const DEFAULT_DISTANCE := 5.5
const PITCH_MIN := deg_to_rad(-55.0)
const PITCH_MAX := deg_to_rad(15.0)
const RECENTER_AFTER := 1.5
const RECENTER_SPEED := 2.0
const BASE_SPEED := 3.0


## Unchanged unless `moving` and `idle >= RECENTER_AFTER`; then turns toward hero_yaw (camera
## behind the hero) along the shortest arc by at most RECENTER_SPEED * delta.
static func recenter_yaw(cam_yaw: float, hero_yaw: float, idle: float, moving: bool, delta: float) -> float:
	if not moving or idle < RECENTER_AFTER:
		return cam_yaw
	var diff := wrapf(hero_yaw - cam_yaw, -PI, PI)
	if diff <= -PI + 0.000001:
		diff = PI # exactly opposite: pick the positive arc so the result is deterministic
	var step := RECENTER_SPEED * delta
	if absf(diff) <= step:
		return cam_yaw + diff
	return cam_yaw + signf(diff) * step


## Auto-recenter only while the player is mostly walking forward (move.y < -0.5, up on the
## stick) and the hero already faces within RECENTER_CONE of the camera yaw, so strafing and
## circling don't drag the camera round.
const RECENTER_CONE := deg_to_rad(60.0)


static func wants_recenter(move: Vector2, hero_yaw: float, cam_yaw: float) -> bool:
	return move.y < -0.5 and absf(wrapf(hero_yaw - cam_yaw, -PI, PI)) <= RECENTER_CONE


## Yaw that puts the camera behind the hero looking toward the target (flat, y ignored).
static func lock_yaw(hero_pos: Vector3, target_pos: Vector3) -> float:
	var d := target_pos - hero_pos
	return atan2(-d.x, -d.z)


static func clamp_pitch(p: float) -> float:
	return clampf(p, PITCH_MIN, PITCH_MAX)


## Arm length given the desired distance and the distance to the first hit (-1 = no hit).
static func spring_length(desired: float, hit_dist: float, margin := 0.2) -> float:
	if hit_dist < 0.0:
		return desired
	return minf(desired, maxf(0.6, hit_dist - margin))


## Returns the new (yaw, pitch). cam is in rate units: stick right turns the camera right
## (yaw decreases), stick up looks up. invert_y flips pitch. Pitch is clamped.
static func apply_input(yaw: float, pitch: float, cam: Vector2, sens: float, invert_y: bool, delta: float) -> Vector2:
	var k := BASE_SPEED * sens * delta
	var py := -cam.y * k
	if invert_y:
		py = -py
	return Vector2(yaw - cam.x * k, clamp_pitch(pitch + py))


## Stick response: gentle near the centre for fine aim, full speed at the rim; up and down turn
## slower than left and right.
static func stick_curve(cam: Vector2) -> Vector2:
	var v := cam.limit_length(1.0)
	return Vector2(v.x, v.y * 0.7) * lerpf(0.35, 1.0, v.length())


## How far the view slides from the hero toward a locked target, so both stay in frame.
static func lock_shift(hero_pos: Vector3, target_pos: Vector3) -> Vector3:
	return ((target_pos - hero_pos) * 0.22).limit_length(1.5)


## Arm length after `delta`: straight in when something is in the way (`hit` < `cur`), slowly back
## out when it clears, so trees and corners don't make the view jump.
static func ease_arm(cur: float, hit: float, want: float, delta: float) -> float:
	if hit < cur - 0.05:
		return minf(hit + 0.2, want)
	return lerpf(cur, want, 1.0 - exp(-3.5 * delta))
