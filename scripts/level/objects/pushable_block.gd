class_name PushableBlock
extends AnimatableBody3D
## A block pushed one cell at a time. The origin sits on the floor top of its cell.

const PUSH_TIME: float = 0.4
const WORLD_MASK: int = 1 | 2 | 4 # world, hero, enemy

var weight: String = "light" # "light" | "heavy"
var _moving: bool = false
var _home: Variant = null
var _tween: Tween = null


func _init() -> void:
	add_to_group("pushable")  # Teks's gust finds light blocks through this group


## Puts the block back on its marker cell (death respawn / restart from checkpoint).
func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_moving = false
	if _home != null:
		position = _home


## Moves exactly one cell along `dir` (x/z only) when the target is a floor cell at the same
## height and nothing blocks it. Returns false and leaves the block where it is otherwise.
func try_push(dir: Vector3i, can_push_heavy: bool, layout: LevelLayout) -> bool:
	if _moving:
		return false
	if _home == null:
		_home = position
	if weight == "heavy" and not can_push_heavy:
		return false
	if dir.y != 0 or absi(dir.x) + absi(dir.z) != 1:
		return false
	var size: float = layout.cell
	var col: int = floori(position.x / size)
	var row: int = floori(position.z / size)
	var target_cell: Dictionary = layout.cell_at(col + dir.x, row + dir.z)
	if target_cell.is_empty() or str(target_cell.piece) != "floor":
		return false
	if int(target_cell.h) != roundi(position.y):
		return false
	var target := Vector3(
		(float(col + dir.x) + 0.5) * size, position.y, (float(row + dir.z) + 0.5) * size
	)
	if is_inside_tree() and not _target_free(target, size):
		return false
	if not is_inside_tree():
		position = target
		return true
	_moving = true
	_tween = create_tween()
	_tween.tween_property(self, "position", target, PUSH_TIME)
	_tween.finished.connect(func() -> void: _moving = false)
	return true


func _target_free(target_local: Vector3, size: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(size * 0.8, 1.5, size * 0.8)
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = box
	params.transform = Transform3D(
		Basis.IDENTITY, global_position + (target_local - position) + Vector3(0.0, 0.9, 0.0)
	)
	params.collision_mask = WORLD_MASK
	params.exclude = [get_rid()]
	return space.intersect_shape(params, 1).is_empty()
