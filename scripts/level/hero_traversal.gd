class_name HeroTraversal
extends RefCounted
## Ledge, ladder, push and crawl handling for Hero. Move-only split of hero.gd: every state
## variable and constant stays on Hero (`hero.*`, `Hero.*`); this helper only reads and writes them.

## Longest press on an already pushed block that still counts as a push, not a hold to reset.
const PUSH_TAP := 0.3

var hero: Hero

var _use_t := -1.0  # how long Interact has been down on a pushed block; < 0: no press
var _use_frame := -10


# --- crawl --------------------------------------------------------------------------------------


func update_crawl() -> void:
	var want := false
	for a in hero._areas:
		if a.is_in_group("crawl"):
			want = true
			break
	if want != hero._crawling:
		set_crawl(want)


# --- push -------------------------------------------------------------------------------------


## Interact on the block in front, without needing the stick. A press pushes it one cell. Once it
## has been pushed, a press while standing still could also be the start of the hold that sends it
## home, so that push waits for a release within PUSH_TAP s. Returns true when a push started.
func tick_block_use(delta: float, inp: HeroInput, wish: Vector3) -> bool:
	var frame := Engine.get_physics_frames()
	if frame - _use_frame > 1:
		_use_t = -1.0  # interrupted (hurt, dodge, push...): that press is over
	_use_frame = frame
	var block := hero.interact_target as PushableBlock
	var still := wish.length() < 0.3
	if block == null:
		_use_t = -1.0
		return false
	if inp.pressed.get("interact", false):
		_use_t = -1.0
		if block.pushed and still:
			_use_t = 0.0
			return false
		return _push_block(-hero._front_normal)
	if _use_t < 0.0:
		return false
	if not still:
		_use_t = -1.0
		return false
	if inp.held.get("interact", false):
		_use_t += delta
		block.hold_tick(delta)
		return false
	var tapped := _use_t < PUSH_TAP
	_use_t = -1.0
	return tapped and _push_block(-hero._front_normal)


## Interact held while walking into the block: keeps pushing, cell after cell.
func try_push(wish: Vector3) -> bool:
	if wish.length() < 0.3:
		return false
	return _push_block(wish)


func _push_block(wish: Vector3) -> bool:
	if not (hero.interact_target is PushableBlock) or hero.layout == null:
		return false
	if hero._front_dist > Hero.PUSH_REACH:
		return false
	var gd := _grid_dir(wish)
	var into := Vector3(gd.x, 0.0, gd.z)
	if into.dot(-hero._front_normal) < 0.5:
		return false
	if not (hero.interact_target as PushableBlock).try_push(gd, hero.can_push_heavy(), hero.layout):
		return false
	hero._push_dir = gd
	hero.facing = atan2(-into.x, -into.z)
	hero.rotation.y = hero.facing
	hero._state_t = PushableBlock.PUSH_TIME
	hero._release_kit_holds()
	hero.state = Hero.State.PUSH
	return true


static func _grid_dir(v: Vector3) -> Vector3i:
	if absf(v.x) > absf(v.z):
		return Vector3i(int(signf(v.x)), 0, 0)
	return Vector3i(0, 0, int(signf(v.z)))


## The hero walks along with the block at the block's own speed.
func tick_push(delta: float) -> void:
	var speed := (hero.layout.cell if hero.layout else 2.0) / PushableBlock.PUSH_TIME
	hero.velocity.x = hero._push_dir.x * speed
	hero.velocity.z = hero._push_dir.z * speed
	if not hero.is_on_floor():
		hero.velocity.y -= Hero.GRAVITY * delta
	hero.move_and_slide()
	if hero._state_t <= 0.0:
		hero.velocity.x = 0.0
		hero.velocity.z = 0.0
		hero.state = Hero.State.IDLE


# --- ledge --------------------------------------------------------------------------------------


func wants_ledge() -> bool:
	if hero.state == Hero.State.AIR:
		return true
	return (hero.state == Hero.State.MOVE or hero.state == Hero.State.IDLE) and hero.is_on_wall()


func try_ledge() -> bool:
	var dir := hero._facing_dir()
	var foot := hero.global_position
	var chest := foot + Vector3.UP * 0.8
	if hero._ray(chest, chest + dir * 0.6).is_empty():
		return false
	var top_from := foot + Vector3.UP * 1.4 + dir * 0.5
	var top := hero._ray(top_from, top_from + Vector3.DOWN * 2.0)
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return false
	if (top.collider as Node).is_in_group("no_ledge"):
		return false
	var top_y: float = top.position.y
	var ref_y := foot.y
	if hero.state == Hero.State.AIR:
		ref_y = minf(foot.y, hero.last_ground_y)
	if not HeroMotion.ledge_climbable(ref_y, top_y):
		return false
	var dest: Vector3 = top.position + dir * 0.1
	if not _fits_at(dest):
		return false
	_start_ledge(dest)
	return true


## Whether a standing capsule rests clear of the world with its feet at `feet`.
func _fits_at(feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = Hero.RADIUS - 0.03
	cap.height = Hero.STAND_HEIGHT
	var p := PhysicsShapeQueryParameters3D.new()
	p.shape = cap
	p.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (Hero.STAND_HEIGHT * 0.5 + 0.06))
	p.collision_mask = Hero.MASK_WORLD
	p.exclude = [hero.get_rid()]
	return hero.get_world_3d().direct_space_state.intersect_shape(p, 1).is_empty()


func _start_ledge(dest: Vector3) -> void:
	hero.drop_carried()
	hero._release_kit_holds()
	hero.state = Hero.State.LEDGE
	hero.velocity = Vector3.ZERO
	hero._ledge_cd = 0.4
	hero._kill_tween()
	var up := Vector3(hero.global_position.x, dest.y + 0.02, hero.global_position.z)
	hero._tween = hero.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	hero._tween.tween_property(hero, "global_position", up, Hero.LEDGE_TIME * 0.55)
	hero._tween.tween_property(hero, "global_position", dest + Vector3.UP * 0.02, Hero.LEDGE_TIME * 0.45)
	hero._tween.finished.connect(_on_ledge_done)


func _on_ledge_done() -> void:
	if hero.state == Hero.State.LEDGE:
		hero.velocity = Vector3.ZERO
		hero.state = Hero.State.IDLE


# --- ladder -------------------------------------------------------------------------------------


func try_ladder(wish: Vector3) -> bool:
	if hero._ladder_cd > 0.0 or wish.length() < 0.3:
		return false
	for a in hero._areas:
		if not a.is_in_group("ladder"):
			continue
		var top_y: float = float(a.get_meta("top_y", 0.0))
		if hero.global_position.y >= top_y - 0.3:
			continue
		var up_dir := _ladder_dir(a)
		if wish.normalized().dot(up_dir) <= 0.75:
			continue
		hero._ladder = a
		# Step onto the ladder face (just inside the cell, on the entry side).
		var cell := hero.layout.cell if hero.layout else 2.0
		var c := a.global_position
		var along := (hero.global_position - c).dot(up_dir)
		var want_along := -(cell * 0.5 - 0.5)
		hero.global_position += up_dir * (want_along - along)
		hero.facing = atan2(-up_dir.x, -up_dir.z)
		hero.rotation.y = hero.facing
		hero.velocity = Vector3.ZERO
		hero.drop_carried()
		hero._release_kit_holds()
		hero.state = Hero.State.LADDER
		return true
	return false


func tick_ladder(_delta: float, inp: HeroInput) -> void:
	var lad := hero._ladder
	if lad == null or not is_instance_valid(lad) or not hero._areas.has(lad):
		_leave_ladder()
		return
	if inp.pressed.get("jump", false):
		hero.velocity = -hero._facing_dir() * 2.5 + Vector3.UP * 4.0
		_leave_ladder(Hero.State.AIR)
		return
	var top_y: float = float(lad.get_meta("top_y", 0.0))
	hero.velocity = Vector3(0.0, -inp.move.y * Hero.LADDER_SPEED, 0.0)
	hero.move_and_slide()
	hero.rotation.y = hero.facing
	if hero.global_position.y >= top_y and inp.move.y < 0.0:
		_step_off_top(top_y)
	elif hero.is_on_floor() and inp.move.y > 0.0:
		_leave_ladder()


## Direction you face going up, from the ladder's `dir` meta (n = -Z, s = +Z, e = +X, w = -X).
static func _ladder_dir(a: Node) -> Vector3:
	match str(a.get_meta("dir", "n")):
		"s":
			return Vector3(0, 0, 1)
		"e":
			return Vector3(1, 0, 0)
		"w":
			return Vector3(-1, 0, 0)
	return Vector3(0, 0, -1)


## At the top: walk one cell from the ladder's centre along `dir` onto the platform. If there
## is no floor there, just stop at the top. Climbing down from the top stays unsupported (the
## hero has to jump off or walk away).
func _step_off_top(top_y: float) -> void:
	var dir := _ladder_dir(hero._ladder)
	var cell := hero.layout.cell if hero.layout else 2.0
	var c: Vector3 = hero._ladder.global_position
	var dest := Vector3(c.x, top_y, c.z) + dir * cell
	var down := hero._ray(dest + Vector3.UP * 0.6, dest + Vector3.DOWN * 1.0)
	_leave_ladder()
	if down.is_empty() or not _fits_at(down.position):
		hero.global_position.y = top_y
		return
	var land: Vector3 = down.position + Vector3.UP * 0.02
	hero._release_kit_holds()
	hero.state = Hero.State.LEDGE
	hero.velocity = Vector3.ZERO
	hero._tween = hero.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	hero._tween.tween_property(hero, "global_position", Vector3(hero.global_position.x, land.y, hero.global_position.z), 0.1)
	hero._tween.tween_property(hero, "global_position", land, 0.3)
	hero._tween.finished.connect(_on_ledge_done)


func _leave_ladder(next: Hero.State = Hero.State.IDLE) -> void:
	hero._ladder = null
	hero._ladder_cd = 0.5
	hero.state = next


# --- rides (bounce mushrooms and the crystal lift) ---------------------------------------------


## Carries the hero along `path` (t 0..1 -> world position) for `seconds`, safe from harm, and
## sets them down at `land` (the floor there). False when they can't be carried now.
func start_ride(path: Callable, seconds: float, land: Vector3) -> bool:
	if hero.state in [Hero.State.DEAD, Hero.State.RIDE, Hero.State.LEDGE, Hero.State.LADDER] or not hero.is_inside_tree():
		return false
	hero._release_kit_holds()
	hero._kill_tween()
	hero.state = Hero.State.RIDE
	hero.velocity = Vector3.ZERO
	hero._iframes = seconds + 0.2
	var flat := land - hero.global_position
	if Vector2(flat.x, flat.z).length() > 0.2:
		hero.facing = atan2(-flat.x, -flat.z)
		hero.rotation.y = hero.facing
	hero._tween = hero.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	hero._tween.tween_method(func(t: float) -> void: hero.global_position = path.call(t), 0.0, 1.0, maxf(seconds, 0.05))
	hero._tween.finished.connect(func() -> void:
		if hero.state == Hero.State.RIDE:
			hero.velocity = Vector3.ZERO
			hero.last_ground_y = land.y
			hero.state = Hero.State.IDLE)
	return true


# --- dodge --------------------------------------------------------------------------------------


func try_dodge(wish: Vector3) -> bool:
	var ok := false
	if hero.kit:
		ok = hero.kit.dodge()
	else:
		ok = hero.vitals.spend(Hero.DODGE_COST)
	if not ok:
		return false
	hero.drop_carried()
	var locked := hero.lock_target != null and is_instance_valid(hero.lock_target)
	var dir := hero._facing_dir() * (-1.0 if locked else 1.0)  # no stick, locked on: hop back
	if wish.length() > 0.1:
		dir = wish.normalized()
	hero.begin_dodge(dir)
	hero.dodged.emit()
	Audio.sfx("dodge")
	return true


# --- front target, collider, safe ground --------------------------------------------------------


func set_crawl(on: bool, force := false) -> void:
	if on == hero._crawling and not force:
		return
	hero._crawling = on
	var h := Hero.CRAWL_HEIGHT if on else Hero.STAND_HEIGHT
	hero._shape.height = h
	hero._shape.radius = minf(Hero.RADIUS, h * 0.5)
	hero._col.position.y = h * 0.5
	if hero.figure:
		hero.figure.set_crouch(on)


## Interact target, in priority order: what the hero carries (so a press puts it down), a
## block in front, else the nearest "interactable" area overlapping the interact sensor.
func update_front() -> void:
	hero.interact_target = null
	if hero.carrying != null and is_instance_valid(hero.carrying):
		hero.interact_target = hero.carrying
		return
	var from := hero.global_position + Vector3.UP * 0.5
	var hit := hero._ray(from, from + hero._facing_dir() * Hero.INTERACT_REACH)
	if not hit.is_empty() and hit.collider is PushableBlock:
		hero.interact_target = hit.collider as Node3D
		hero._front_dist = from.distance_to(hit.position)
		hero._front_normal = hit.normal
		return
	var best_d := INF
	for a in hero._areas:
		if not is_instance_valid(a) or not a.is_in_group("interactable"):
			continue
		var d := a.global_position.distance_to(hero.global_position)
		if d < best_d:
			best_d = d
			hero.interact_target = a


func update_safe(delta: float) -> void:
	hero._safe_t += delta
	if hero._safe_t < Hero.SAFE_INTERVAL or hero.layout == null or not hero.is_on_floor():
		return
	hero._safe_t = 0.0
	var pos := hero.global_position
	var under := hero._ray(pos + Vector3.UP * 0.2, pos + Vector3.DOWN * 0.6)
	if under.is_empty() or not (under.collider is StaticBody3D) or under.collider is PushableBlock:
		return
	var col := floori(pos.x / hero.layout.cell)
	var row := floori(pos.z / hero.layout.cell)
	var c: Dictionary = hero.layout.cell_at(col, row)
	if not c.is_empty() and (str(c.piece) == "floor" or str(c.piece) == "bridge") and not _blocked_cell(col, row):
		hero.last_safe = hero.layout.world_pos(col, row)


## A cell holding a gate or a barrier marker can be shut (or a wall) when the hero falls back,
## so it never counts as safe ground.
func _blocked_cell(col: int, row: int) -> bool:
	for t in ["gate", "barrier"]:
		for m in hero.layout.markers_of(t):
			if LevelBuilder._marker_cell(m) == Vector2i(col, row):
				return true
	return false
