class_name Hurtbox
extends Area3D
## Receives hits. `owner_node` must implement `take_hit(info: HitInfo) -> void`.
## Hero hurtbox: layer hero_hit (bit 8). Enemy hurtbox: layer enemy_hit (bit 16).

const LAYER_HERO_HIT := 8
const LAYER_ENEMY_HIT := 16

var owner_node: Node = null


func _init() -> void:
	monitoring = false
	monitorable = true
	collision_layer = 0
	collision_mask = 0


func set_team(team: String) -> void:
	collision_layer = LAYER_HERO_HIT if team == "hero" else LAYER_ENEMY_HIT
	collision_mask = 0
