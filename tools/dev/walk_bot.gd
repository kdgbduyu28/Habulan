extends SceneTree
## Walks a hero through a level with real movement and collision, to find places the solver calls
## open but a body can't pass: a decoration in the way, a step too high, a bridge that doesn't meet
## its bank. Puzzles are taken as solved (gates and bridges open, barriers gone) and enemies are
## removed; it is about the ground, not the puzzles. Lifts, mirrors and other long hops teleport.
##   godot --headless --fixed-fps 60 --path . -s res://tools/dev/walk_bot.gd -- --test-save \
##     --level=3-1 --hero=totoy
## Prints one line per snag, then "WALK 3-1 totoy: visited 41/41, 612 cells, 0 snags".

const PATIENCE := 2.6
const SOLID := ["Barrier", "ThornWall", "PushableBlock", "FireVent", "WindZone", "Corruption", "GearRoller", "DragZone", "Trap"]
const SKIP := ["start", "enemy", "encounter", "extra", "decor", "landmark"]

class Always extends Node:
	signal active_changed(on: bool)
	func is_active() -> bool:
		return true

var lvl = null
var l = null
var over := {}
var hops := {}
var snags := 0
var walked := 0
var shut := {}


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	await process_frame
	var LV = load("res://scripts/core/layout_validator.gd")
	var PS = load("res://scripts/core/puzzle_solver.gd")
	var WP = load("res://scripts/worlds/world_packs.gd")
	var game := root.get_node("Game")
	for i in WP.every_item():
		game.save.upgrades[i] = true
	lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	l = lvl.layout
	var hero = lvl.hero
	var solved: Dictionary = LV._solves(l, {"has_charm": true, "items": WP.every_item()})[game.selected_hero]
	var opts := {"has_charm": true, "items": WP.every_item()}
	over = PS.overrides_for(l, solved.puzzle, solved.solved.active, opts)
	hops = PS.hops(l, solved.solved.active, opts)
	_open_everything(solved.solved.active)
	for i in 240:
		_calm()
		await physics_frame
	var at: Vector2i = LV.cell_of(l.markers_of("start")[0])
	var todo := {}
	var last: Array = []
	for m in l.data.markers:
		var c: Vector2i = LV.cell_of(m)
		if SKIP.has(str(m.type)) or not solved.solved.reached.has(c):
			continue
		if str(m.type) in ["exit", "level_exit"]:
			last.append(c)
			shut[c] = true
		else:
			todo[c] = str(m.get("id", m.type))
	var total := todo.size() + last.size()
	var visited := 0
	while not todo.is_empty() or not last.is_empty():
		var tree := _spread(at, LV)
		var goal := Vector2i(-1, -1)
		for c in tree.order:
			if todo.has(c):
				goal = c
				break
		if goal.x < 0:
			if last.is_empty():
				break
			goal = last.pop_back()
			shut.clear()
			tree = _spread(at, LV)
			if not tree.from.has(goal):
				print("   exit %s not reached from %s, which connects to %d cells" % [goal, at, tree.order.size()])
				continue
		todo.erase(goal)
		var path: Array[Vector2i] = []
		var c := goal
		while c != at:
			path.push_front(c)
			c = tree.from[c]
		for n in path:
			await _step(hero, at, n, n == goal, last.is_empty() and todo.is_empty())
			at = n
			walked += 1
		visited += 1
	print("WALK %s %s: visited %d/%d, %d cells, %d snags" % [l.id, game.selected_hero, visited, total, walked, snags])
	for t in todo:
		print("   one-way: no route left to ", todo[t], " ", t)
	quit()


## Shortest routes over the solved level from `at`.
func _spread(at: Vector2i, LV) -> Dictionary:
	var from := {at: at}
	var order: Array[Vector2i] = [at]
	var i := 0
	while i < order.size():
		var cur := order[i]
		i += 1
		if shut.has(cur):
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if not from.has(n) and LV._walkable(l, over, n) and LV._can_step(LV._cell(l, over, cur), LV._cell(l, over, n)):
				from[n] = cur
				order.append(n)
		for n in hops.get(cur, []):
			if not from.has(n) and LV._walkable(l, over, n):
				from[n] = cur
				order.append(n)
	return {"from": from, "order": order}


func _floor(c: Vector2i) -> float:
	var LB = load("res://scripts/level/level_builder.gd")
	return float(LB.floor_height(over.get(c, l.cell_at(c.x, c.y))))


## Walks from cell `a` to its neighbour `b`. A solid thing at the goal counts as reached from beside it.
func _step(hero, a: Vector2i, b: Vector2i, is_goal: bool, leaving: bool) -> void:
	var to: Vector3 = l.world_pos(b.x, b.y, _floor(b))
	if (hops.get(a, []) as Array).has(b) or absi(a.x - b.x) + absi(a.y - b.y) > 1:
		await _landed(hero)
		_put(hero, to)
		await physics_frame
		return
	await _landed(hero)
	var t := 0.0
	while true:
		_calm()
		var d: Vector3 = to - hero.global_position
		d.y = 0.0
		if d.length() < 0.55 and absf(hero.global_position.y - to.y) < 1.3:
			break
		t += 1.0 / 60.0
		if hero.state == 10:
			# A cap or an updraft on the way took hold: let it finish, then carry on from here.
			await _landed(hero)
			_put(hero, to)
			await physics_frame
			return
		if t > 0.8 and (is_goal or leaving) and d.length() < 2.3:
			break
		if t > PATIENCE or hero.global_position.distance_to(to) > 9.0:
			snags += 1
			var hit := PackedStringArray()
			for i in hero.get_slide_collision_count():
				var k = hero.get_slide_collision(i)
				var o = k.get_collider()
				if o != null and absf(k.get_normal().y) < 0.7:
					hit.append("%s<%s>" % [o.name, o.get_parent().name])
			print("   snag %s -> %s (%s -> %s) hero at %s state %s against %s" % [a, b, str(l.cell_at(a.x, a.y).get("piece", "?")),
					str(l.cell_at(b.x, b.y).get("piece", "?")), str(hero.global_position.snapped(Vector3.ONE * 0.1)), str(hero.get("state")), ", ".join(hit)])
			if hero.global_position.distance_to(to) > 9.0:
				print("      it fell there and was put back: nothing holds a player")
			else:
				await _escape(hero, a, b)
			_put(hero, to)
			await physics_frame
			break
		d = d.normalized()
		var v := Vector2(d.x, d.z).rotated(hero.cam_yaw)
		_axis("move_left", "move_right", v.x)
		_axis("move_forward", "move_back", v.y)
		if fmod(t, 0.7) > 0.35 and t > 0.4 or to.y - hero.global_position.y > 0.45:
			if int(t * 60.0) % 24 == 0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		await physics_frame
	Input.action_release("jump")


## Is it only a slow spot, or a trap? Lets go, then runs and jumps eight ways from where it hangs.
func _escape(hero, a: Vector2i, b: Vector2i) -> void:
	var here: Vector3 = hero.global_position
	for s in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		Input.action_release(s)
	for i in 60:
		_calm()
		await physics_frame
	var rests: bool = hero.is_on_floor()
	var from: Vector3 = hero.global_position
	var ways := 0
	for k in 8:
		hero.global_position = from
		hero.velocity = Vector3.ZERO
		var v := Vector2.RIGHT.rotated(TAU * k / 8.0)
		_axis("move_left", "move_right", v.x)
		_axis("move_forward", "move_back", v.y)
		for i in 55:
			_calm()
			if i == 12:
				Input.action_press("jump")
			elif i == 20:
				Input.action_release("jump")
			await physics_frame
		if _flat(hero.global_position - from).length() > 1.5:
			ways += 1
	_axis("move_left", "move_right", 0.0)
	_axis("move_forward", "move_back", 0.0)
	print("      %s from %s: lands %s, %s, gets away %d of 8 ways%s" % ["free" if ways > 0 else "TRAP", here.snapped(Vector3.ONE * 0.1),
			from.snapped(Vector3.ONE * 0.1), "on its feet" if rests else "hanging", ways, "" if ways > 0 else " (%s -> %s)" % [a, b]])


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Waits while a lift, bounce or root carries the hero.
func _landed(hero) -> void:
	for i in 400:
		if hero.state != 10:
			return
		_calm()
		await physics_frame


func _put(hero, p: Vector3) -> void:
	hero.global_position = p + Vector3.UP * 0.15
	hero.velocity = Vector3.ZERO


func _axis(neg: String, pos: String, v: float) -> void:
	Input.action_release(neg)
	Input.action_release(pos)
	if absf(v) > 0.02:
		Input.action_press(pos if v > 0.0 else neg, absf(v))


## Nothing may hurt, stop or pause the walk.
func _calm() -> void:
	paused = false
	if lvl.dialogue_box != null and is_instance_valid(lvl.dialogue_box):
		lvl.dialogue_box.skip()
	var v = lvl.hero.get("vitals")
	if v != null:
		v.quarters = v.max_quarters
		v.stamina = v.stamina_max


func _open_everything(active: Dictionary) -> void:
	lvl.encounters.clear()
	# Brushing the exit on the way past would win the level, and the hero would take no more input.
	for e in lvl.find_children("*", "Area3D", true, false):
		if e.has_method("finish") and e.has_signal("reached"):
			e.set_deferred("monitoring", false)
	var on := Always.new()
	root.add_child(on)
	for n in lvl.find_children("*", "Node", true, false):
		var s = n.get_script()
		var kind := str(s.get_global_name()) if s != null else ""
		if n.is_in_group("enemy") or n.is_in_group("enemies") or n is CharacterBody3D and n != lvl.hero:
			n.queue_free()
		elif SOLID.has(kind):
			n.queue_free()
		elif n.has_method("hold_open"):
			n.hold_open(true)
		elif n.has_method("add_source") and "sources" in n:
			n.sources.clear()
			n.add_source(on)
		if n.has_method("reveal"):
			n.reveal(9999.0)
