class_name Brain
extends RefCounted
## Enemy behaviour. Subclasses override physics(); helpers for melee are here.

const STRIKE_DELAY := 0.25

var e: Enemy


func _init(enemy: Enemy) -> void:
	e = enemy


func physics(_delta: float) -> void:
	pass


func on_hurt(_amount: int) -> void:
	pass


func hero() -> Hero:
	return e.hero()


## Basic melee: in range and off cooldown -> swing, land after a short delay if still close.
func try_melee(mult := 1.0) -> bool:
	if e.attack_cd > 0.0 or e.distance_to_hero() > float(e.def.get("attack_range", 1.3)):
		return false
	e.attack_cd = float(e.def.get("attack_interval", 1.0))
	e.stop()
	if e.anim != null:
		e.anim.upper(e.def.get("attack_anim", "1H_Melee_Attack_Chop"))
	e.get_tree().create_timer(STRIKE_DELAY, false).timeout.connect(_land.bind(mult))
	return true


func _land(mult: float) -> void:
	if not is_instance_valid(e) or e.dead or e.stun_time > 0.0:
		return
	if e.distance_to_hero() <= float(e.def.get("attack_range", 1.3)) + 0.5:
		e.strike(mult)


## Steer away from close neighbours so swarms spread around the hero.
func separation(radius := 1.1) -> Vector3:
	var push := Vector3.ZERO
	for o in e.get_tree().get_nodes_in_group("enemy"):
		if o == e:
			continue
		var d: Vector3 = e.global_position - o.global_position
		d.y = 0.0
		var l := d.length()
		if l > 0.001 and l < radius:
			push += d / l * (radius - l)
	return push
