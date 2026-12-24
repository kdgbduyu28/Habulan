class_name ThornCrawler
extends Enemy
## Thorn crawler (brain "crawler"): a low, slow bramble that plants thorns where it walks, so a
## fight with it slowly takes the floor away. Its thorns wither with it.

const PLANT_EVERY := 1.1
const PATCH_LIFE := 5.0
const MAX_PATCHES := 5

var patches: Array = []

var _plant_t := 0.6


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _alive or _state != "chase" or not is_on_floor():
		return
	_plant_t -= delta
	if _plant_t <= 0.0:
		_plant_t = PLANT_EVERY
		plant()


func plant() -> void:
	patches = patches.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	if patches.size() >= MAX_PATCHES or get_parent() == null:
		return
	patches.append(GroundPatch.spawn(get_parent(), global_position - _forward() * 0.6, "thorns", PATCH_LIFE))


func _die() -> void:
	for p: Variant in patches:
		if is_instance_valid(p):
			(p as GroundPatch).wither()
	super._die()
