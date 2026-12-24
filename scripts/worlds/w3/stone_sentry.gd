class_name StoneSentry
extends Enemy
## Stone sentry (brain "sentry"): it stands among the statues until someone comes close, then
## wakes with a grind and slams the ground, sending out a shock ring. Blows on the sleeping
## statue only wake it.

const WAKE_TIME := 0.8
const RING_REACH := 4.5

var last_ring: ShockRing = null


func is_asleep() -> bool:
	return _state == "idle"


## A statue: no bar, no lock and no mark until it wakes.
func is_hidden() -> bool:
	return is_asleep()


func _ready() -> void:
	super._ready()
	remove_from_group("lockable")


func _alert_state() -> String:
	return "wake"


func _decide(dist: float, seen: bool) -> String:
	if _state == "idle":
		return "wake" if seen and dist <= float(_def.get("aggro", 5.0)) else "idle"
	if _state == "wake":
		return "chase" if _state_time >= WAKE_TIME else "wake"
	var next := super._decide(dist, seen)
	return "chase" if next == "idle" else next  # once awake it stays awake


func _enter(next: String) -> void:
	super._enter(next)
	var lk := _elook as SentryLook
	if lk != null:
		lk.pose(next)
	if next == "wake":
		add_to_group("lockable")
		voice()
		var lv := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
		if lv != null:
			lv.dust(global_position, 10, 1.4)
	elif next == "attack" and is_inside_tree() and get_parent() != null:
		_hitbox.cancel()
		Audio.sfx_at("slam", global_position, 1.1)
		last_ring = ShockRing.new()
		last_ring.damage_q = int(_def.get("damage_q", 3))
		last_ring.reach = RING_REACH
		last_ring.attacker = self
		get_parent().add_child(last_ring)
		last_ring.global_position = global_position + _forward() * 0.6


func take_hit(info: HitInfo) -> void:
	if _alive and info != null and is_asleep():
		Audio.sfx_at("block", global_position, 0.8)
		_enter("wake")
		return
	super.take_hit(info)
