class_name WindWisp
extends Wisp
## Wind wisp (brain "wind"): its shot hardly hurts, but it bursts into a gust that shoves
## whoever is near it. Beside a drop, that is worse.

const BURST := 2.2


## A short gust from one place: pushes the hero along `dir` while it lasts.
class Shove extends Node3D:
	const TIME := 0.4
	const SPEED := 8.0
	var dir := Vector3.FORWARD
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		_t += delta
		var hero := Hero.current(get_tree())
		if hero != null:
			hero.wind += dir * SPEED * (1.0 - _t / TIME)
		if _t >= TIME:
			queue_free()


func _cast_orb() -> void:
	super._cast_orb()
	if last_orb == null or not is_instance_valid(last_orb):
		return
	var way := last_orb.dir
	last_orb.spent.connect(func(at: Vector3) -> void: burst(at, way))


## The shot's end: a shove when the hero is close to it.
func burst(at: Vector3, way: Vector3) -> Shove:
	if not is_inside_tree():
		return null
	Audio.sfx_at("gust_blow", at, 1.4)
	var hero := Hero.current(get_tree())
	if hero == null or hero.global_position.distance_to(at) > BURST:
		return null
	way.y = 0.0
	var s := Shove.new()
	s.dir = way.normalized() if way.length() > 0.01 else Vector3.FORWARD
	get_parent().add_child(s)
	return s
