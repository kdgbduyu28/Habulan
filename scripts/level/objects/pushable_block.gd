class_name PushableBlock
extends AnimatableBody3D
## A block pushed one cell at a time: a press of Interact (HeroTraversal.tick_block_use), or
## Interact held while walking into it. The origin sits on the floor top of its cell. Once it has
## been pushed, holding Interact on it for HOLD_RESET s sends it back to its home cell (a stuck
## block in a corner), fading out and in; it refuses while the home cell is occupied.

const PUSH_TIME: float = 0.4
const WORLD_MASK: int = 1 | 2 | 4 # world, hero, enemy
const HOLD_RESET: float = 1.5
const FADE_TIME: float = 0.2

var weight: String = "light" # "light" | "heavy"
## True once it has left its home cell (the prompt then offers the reset).
var pushed: bool = false
var _moving: bool = false
var _home: Variant = null
var _tween: Tween = null
var _cell: float = 2.0
var _hold_t: float = 0.0
var _hold_frame: int = -10
var _resetting: bool = false


func _init() -> void:
	add_to_group("pushable")  # Teks's gust finds light blocks through this group


## Puts the block back on its marker cell (death respawn / restart from checkpoint).
func reset() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_moving = false
	_resetting = false
	_hold_t = 0.0
	pushed = false
	_set_fade(1.0)
	if _home != null:
		position = _home


## The Use prompt: also the hold reset once it has been pushed.
func prompt() -> String:
	return "Push (hold: reset)" if pushed else "Push"


## Whether `hero` is strong enough for this block (the prompt says so when not).
func can_be_pushed_by(hero: Hero) -> bool:
	return weight != "heavy" or hero == null or hero.can_push_heavy()


## One physics step of Interact held on it (the Hero calls this). After HOLD_RESET s of holding
## it starts the reset (true); a gap of more than a step starts the count again.
func hold_tick(delta: float) -> bool:
	if not pushed or _moving or _resetting:
		_hold_t = 0.0
		return false
	var frame := Engine.get_physics_frames()
	if frame - _hold_frame > 1:
		_hold_t = 0.0
	_hold_frame = frame
	_hold_t += delta
	if _hold_t < HOLD_RESET:
		return false
	_hold_t = 0.0
	return reset_home()


## 0..1 of the hold needed for a reset (the HUD may show it).
func hold_progress() -> float:
	return clampf(_hold_t / HOLD_RESET, 0.0, 1.0)


## Fades out, moves back to its home cell and fades in. False (nothing happens) when it was never
## pushed, is moving, or the home cell is occupied.
func reset_home() -> bool:
	if not pushed or _moving or _resetting or _home == null:
		return false
	if is_inside_tree() and not _target_free(_home, _cell):
		return false
	if not is_inside_tree():
		position = _home
		pushed = false
		return true
	_resetting = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_fade, 1.0, 0.05, FADE_TIME)
	_tween.tween_callback(_arrive_home)
	_tween.tween_method(_set_fade, 0.05, 1.0, FADE_TIME)
	_tween.tween_callback(func() -> void: _resetting = false)
	return true


## Halfway through the fade: home if it is still free (someone may have stepped in), else it
## fades back in where it was.
func _arrive_home() -> void:
	if _home != null and _target_free(_home, _cell):
		position = _home
		pushed = false


## Visual only (the collision never scales): the meshes shrink as they fade.
func _set_fade(v: float) -> void:
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).scale = Vector3.ONE * v


## Moves exactly one cell along `dir` (x/z only) when the target is a floor cell at the same
## height and nothing blocks it. Returns false and leaves the block where it is otherwise.
func try_push(dir: Vector3i, can_push_heavy: bool, layout: LevelLayout) -> bool:
	if _moving or _resetting:
		return false
	if _home == null:
		_home = position
	_cell = layout.cell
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
	pushed = true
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
