class_name HeroKit
extends Node3D
## Base hero kit. The Hero forwards light/heavy/guard/aim/skill/dodge presses here and treats
## busy() as its ACT state (hero.gd reads kit.busy() every frame). Subclasses override the
## virtual methods. The kit is a child of the hero, so its local frame is the hero's frame.

var hero: Hero = null
var stats: Dictionary = {}


func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	hero = p_hero
	stats = p_stats


## Number stat with default.
func stat(key: String, default: float) -> float:
	return float(stats.get(key, default))


func light() -> void:
	pass


func heavy() -> void:
	pass


func guard(_on: bool, _fresh_press := true) -> void:
	pass


func skill() -> void:
	pass


func aim(_on: bool) -> void:
	pass


## Shared roll: only checks and spends stamina. The Hero performs the roll itself.
func dodge() -> bool:
	if hero == null:
		return false
	return hero.vitals.spend(stat("dodge_cost", 25.0))


func can_push_heavy() -> bool:
	return false


func is_guarding() -> bool:
	return false


## True while in aim mode (Nene). The Hero walks at half speed and faces the camera yaw.
func is_aiming() -> bool:
	return false


## Returns "none" (damage goes through), "block" or "timed" (Hero absorbs the hit).
func on_hit(_info: HitInfo) -> String:
	return "none"


## True while an action animation runs; the Hero is in ACT meanwhile.
func busy() -> bool:
	return false
