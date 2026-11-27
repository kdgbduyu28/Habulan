class_name WaterZone
extends Area3D
## The water cells of a level, one box per cell just under the surface (h - WATER_DROP).
## Level treats the hero entering it as a fall-out: one heart, back to safe ground.

const DEPTH := 2.0
const MASK_HERO := 2


func _init() -> void:
	name = "Water"
	collision_layer = 0
	collision_mask = MASK_HERO
	monitorable = false
	add_to_group("water")


## Adds the cell centred at `centre` (x/z) whose water surface sits below floor `fh`.
func add_cell(centre: Vector3, fh: int, size: float) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, DEPTH, size)
	cs.shape = box
	var top := float(fh) - Kit.WATER_DROP + 0.1
	cs.position = Vector3(centre.x, top - DEPTH * 0.5, centre.z)
	add_child(cs)
