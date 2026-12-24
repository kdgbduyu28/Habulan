class_name BellWraith
extends Wisp
## Bell wraith (brain "wraith"): a drifting shroud round a cracked bell. Every other cast is a toll,
## a ring on the floor that weighs on the feet of anyone inside. A shot that lands while it winds
## up stops its clapper.

const TOLL_REACH := 5.0
const TOLL_LIFE := 3.4

var last_toll: DragZone = null
var _casts := 0


func _figure_height() -> float:
	return 1.1


func next_is_toll() -> bool:
	return _casts % 2 == 0


func _cast_orb() -> void:
	_casts += 1
	if _casts % 2 == 0:
		super._cast_orb()
		return
	Audio.sfx_at("echo_bell", global_position, 0.6, 4.0)
	if get_parent() == null:
		return
	var at := global_position
	at.y = _floor_y()
	# Between the two of them, so the ring is met rather than avoided by standing still.
	if target != null and is_instance_valid(target) and absf(target.global_position.y - at.y) < 1.0:
		at = at.lerp(Vector3(target.global_position.x, at.y, target.global_position.z), 0.5)
	last_toll = DragZone.drop(get_parent(), at, TOLL_REACH, TOLL_LIFE, Color("#b7a0ff"))


func take_hit(info: HitInfo) -> void:
	super.take_hit(info)
	if _alive and info != null and info.source == "shot" and _state == "windup":
		_enter("stagger")


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as WraithLook
	if lk != null:
		lk.swing = next == "windup"
