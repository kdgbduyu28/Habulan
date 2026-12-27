class_name HeroKit
extends Node3D
## Base hero kit. The Hero forwards light/heavy/guard/aim/skill/dodge presses here and treats
## busy() as its ACT state (hero.gd reads kit.busy() every frame). Subclasses override the
## virtual methods. The kit is a child of the hero, so its local frame is the hero's frame.

## The hero just did the move `id` of data/moves.json (the practice yard ticks them off).
signal move_done(id: String)

const SNAP_DEG := 5.0
const SNAP_RANGE := 16.0
## Unlocked, unaimed shots bend toward a lockable within this cone of the hero's facing.
const ASSIST_DEG := 25.0
const MASK_WORLD := 1

var hero: Hero = null
var stats: Dictionary = {}
## The ribbon behind this hero's swings (made on first use).
var trail: SwingTrail = null


func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	hero = p_hero
	stats = p_stats


## Spawn point for a thrown or shot thing: `chest + offset`, pulled back to just before any
## wall between the hero's chest and that point, so nothing spawns inside a wall.
static func clear_spawn(p_hero: Hero, chest: Vector3, offset: Vector3) -> Vector3:
	var want := chest + offset
	if p_hero == null or not p_hero.is_inside_tree() or offset.length() < 0.001:
		return want
	var q := PhysicsRayQueryParameters3D.create(chest, want, 1, [p_hero.get_rid()])
	q.collide_with_areas = false
	q.hit_from_inside = true
	var hit := p_hero.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return want
	if (hit.normal as Vector3) == Vector3.ZERO:
		return chest
	return (hit.position as Vector3) - offset.normalized() * 0.05


## Direction for a shot from `from`. Locked: at the lock target. `aimed` without a lock: along
## the camera, snapped to a "lockable" within SNAP_DEG and SNAP_RANGE, else at the world point
## the camera looks at. Otherwise straight ahead (the hero's facing).
func aim_dir(from: Vector3, aimed: bool) -> Vector3:
	var t: Node3D = hero.lock_target
	if t != null and is_instance_valid(t):
		var p: Vector3 = t.call("lock_point") if t.has_method("lock_point") else t.global_position
		if (p - from).length() > 0.1:
			return (p - from).normalized()
	if aimed and hero.is_inside_tree():
		var cam := hero.get_viewport().get_camera_3d()
		if cam != null:
			var eye := cam.global_position
			var fwd := -cam.global_transform.basis.z
			var snap: Node3D = _snap_target(eye, fwd) if bool(SaveGame.setting("aim_assist", true)) else null
			var at := eye + fwd * SNAP_RANGE * 2.0
			if snap != null:
				at = snap.call("lock_point") if snap.has_method("lock_point") else snap.global_position
			else:
				var q := PhysicsRayQueryParameters3D.create(eye, at, MASK_WORLD)
				var hit := hero.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					at = hit.position
			if (at - from).length() > 0.1:
				return (at - from).normalized()
	return forward_assist(from, SNAP_RANGE)


## Straight ahead (the hero's facing), bent toward the nearest-angle "lockable" (switch or enemy)
## within ASSIST_DEG of it and `max_range` m of `from`, with a clear line, when aim assist is on.
## Free aim on a keyboard or touch stick is 8-way, so far switches need this without a lock.
func forward_assist(from: Vector3, max_range: float) -> Vector3:
	var fwd := hero_forward()
	if not bool(SaveGame.setting("aim_assist", true)) or not hero.is_inside_tree():
		return fwd
	var best: Node3D = null
	var best_angle := ASSIST_DEG
	var space := hero.get_world_3d().direct_space_state
	for n in hero.get_tree().get_nodes_in_group("lockable"):
		if not (n is Node3D) or not n.has_method("lock_point"):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var p: Vector3 = n.call("lock_point")
		var to := p - from
		if to.length() > max_range or to.length() < 0.1:
			continue
		var flat := Vector3(to.x, 0.0, to.z)
		if flat.length() < 0.1:
			continue
		var a := rad_to_deg(fwd.angle_to(flat))
		if a > best_angle:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, p, MASK_WORLD)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.position as Vector3).distance_to(p) > 0.6:
			continue
		best_angle = a
		best = n as Node3D
	if best == null:
		return fwd
	return ((best.call("lock_point") as Vector3) - from).normalized()


## True when an aimed shot would go to something: the lock target or what aim assist snaps to.
func aim_on_target() -> bool:
	if hero.lock_target != null and is_instance_valid(hero.lock_target):
		return true
	var cam := hero.get_viewport().get_camera_3d() if hero.is_inside_tree() else null
	return cam != null and bool(SaveGame.setting("aim_assist", true)) \
			and _snap_target(cam.global_position, -cam.global_transform.basis.z) != null


func _snap_target(eye: Vector3, fwd: Vector3) -> Node3D:
	var best: Node3D = null
	var best_angle := SNAP_DEG
	for n in hero.get_tree().get_nodes_in_group("lockable"):
		if not (n is Node3D) or not n.has_method("lock_point"):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var p: Vector3 = n.call("lock_point")
		if hero.global_position.distance_to(p) > SNAP_RANGE:
			continue
		var a := rad_to_deg(fwd.angle_to(p - eye))
		if a <= best_angle:
			best_angle = a
			best = n as Node3D
	return best


## Leaves a ribbon between two points riding the figure for `seconds`, starting after `delay`.
func swing_trail(a: Node3D, a_at: Vector3, b: Node3D, b_at: Vector3, seconds: float, colour: Color, delay := 0.0) -> void:
	if a == null or b == null or not is_inside_tree():
		return
	if trail == null:
		trail = SwingTrail.new()
		add_child(trail)
	trail.start(a, a_at, b, b_at, seconds, colour, delay)


## The ribbon behind a kicking right foot.
func kick_trail(seconds: float, colour: Color, delay := 0.0) -> void:
	if hero == null or hero.figure == null or not hero.figure.is_model():
		return
	swing_trail(hero.figure.limb("lowerleg.r"), Vector3.ZERO, hero.figure.limb("toes.r"), Vector3(0.0, 0.25, 0.0),
			seconds, colour, delay)


## With aim assist on and no lock, turns a swing toward the nearest foe within `reach` m and
## `half_deg` of where the hero faces (or is steering), so close blows land.
func face_foe(reach := 2.8, half_deg := 75.0) -> void:
	if hero == null or not hero.is_inside_tree() or not bool(SaveGame.setting("aim_assist", true)):
		return
	if hero.lock_target != null and is_instance_valid(hero.lock_target):
		return
	var want := hero_forward()
	if hero.input != null and hero.input.move.length() > 0.3:
		want = HeroMotion.camera_relative(hero.input.move, hero.cam_yaw).normalized()
	var best := Vector3.ZERO
	var best_d := reach
	for n in hero.get_tree().get_nodes_in_group("enemies"):
		if not n is Node3D or (n.has_method("is_alive") and not bool(n.call("is_alive"))):
			continue
		var d := (n as Node3D).global_position - hero.global_position
		if absf(d.y) > 1.5:
			continue
		d.y = 0.0
		if d.length() < 0.05 or d.length() > best_d or rad_to_deg(want.angle_to(d)) > half_deg:
			continue
		best = d
		best_d = d.length()
	if best != Vector3.ZERO:
		hero.turn_to(atan2(-best.x, -best.z))


## How this attack starts: "sprint", "dodge" (just out of one), "air" or "".
func opening() -> String:
	if hero == null:
		return ""
	if hero.sprinting:
		return "sprint"
	if hero.dodge_attack_t > 0.0:
		hero.dodge_attack_t = 0.0
		return "dodge"
	return "air" if hero.is_inside_tree() and not hero.is_on_floor() else ""


## The hero's flat facing direction (-Z at facing 0).
func hero_forward() -> Vector3:
	return Vector3(-sin(hero.facing), 0.0, -cos(hero.facing))


## Touch and HUD labels for the Guard/Aim and Skill buttons.
func button_labels() -> Dictionary:
	return {"guard": "Guard", "skill": "Skill"}


## Number stat with default.
func stat(key: String, default: float) -> float:
	return float(stats.get(key, default))


## Outgoing enemy damage: `base` times the hero's damage_mult (player level), rounded, at
## least 1 when the base is above 0. 0 or less passes through (gust, puzzle taps).
func out_damage(base: int) -> int:
	if base <= 0:
		return base
	var m := hero.damage_mult if hero != null else 1.0
	return maxi(1, roundi(float(base) * m))


func light() -> void:
	pass


func heavy() -> void:
	pass


func guard(_on: bool, _fresh_press := true) -> void:
	pass


func skill() -> void:
	pass


## `_fresh_press` is false when the Hero re-asserts a still-held button after a forced release.
func aim(_on: bool, _fresh_press := true) -> void:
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


## Whether the hero has learned a skill's new move ("quake", "pierce"...; see data/skills.json).
func has_move(id: String) -> bool:
	return stat("move_" + id, 0.0) > 0.0


func did(id: String) -> void:
	move_done.emit(id)


## Living enemies within `r` m of `at` that no wall hides from it, nearest first.
func foes_near(at: Vector3, r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	if hero == null or not hero.is_inside_tree():
		return out
	var space := hero.get_world_3d().direct_space_state
	for n in hero.get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if e == null or not e.is_alive() or e.lock_point().distance_to(at) > r:
			continue
		var q := PhysicsRayQueryParameters3D.create(at, e.lock_point(), MASK_WORLD)
		if space.intersect_ray(q).is_empty():
			out.append(e)
	out.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.lock_point().distance_squared_to(at) < b.lock_point().distance_squared_to(at))
	return out


## One hit of a new move on `e`, pushing away from `at`.
func side_hit(e: Enemy, at: Vector3, damage: int, stagger: int, push: float, element := "") -> void:
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "spell" if element != "" else "melee"
	info.element = element
	info.damage = maxi(1, damage)
	info.stagger = stagger
	info.from_pos = at
	var away := e.global_position - at
	away.y = 0.0
	info.knock = away.normalized() * push
	e.take_hit(info)
	Feedback.hero_hit(e, info, e.lock_point())


## An enemy was beaten (Level tells the hero's kit).
func on_kill(_e: Enemy) -> void:
	pass
