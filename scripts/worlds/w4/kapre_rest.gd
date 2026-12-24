class_name KapreRest
extends Node3D
## The Kapre once he is himself again: he walks to his place in the arena, sits, and smokes in peace.

const PACE := 2.6

var goal := Vector3.ZERO
var look: KapreLook = null

var _seated := false


func setup(def: Dictionary, height: float, at: Vector3, yaw: float, p_goal: Vector3) -> void:
	add_to_group("kapre_rest")
	goal = p_goal
	position = at
	rotation.y = yaw
	var figure := Figure.new()
	add_child(figure)
	var body := figure.setup_empty(height)
	look = KapreLook.new()
	body.add_child(look)
	look.build(def, Figure.BASE_HEIGHT)
	look.free()
	look.pose("walk")


func is_seated() -> bool:
	return _seated


func _physics_process(delta: float) -> void:
	look.idle(delta)
	if _seated:
		return
	var d := goal - position
	d.y = 0.0
	if d.length() < 0.15:
		_seated = true
		look.pose("sit")
		rotation.y += PI  # his back to the wall, his face to the clearing
		Audio.sfx_at("land", global_position, 0.6, 2.0)
		return
	position += d.normalized() * minf(PACE * delta, d.length())
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 0.12)
