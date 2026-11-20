extends Node3D
## Dungeon run: rooms in a line along -Z, each locks while its waves are alive. The last
## room holds the boss. Ends with a portal (clear), the pause menu (retreat) or death.

const CORRIDOR_TILES := 1

var dungeon: Dictionary
var dungeon_id := ""
var hero: Hero
var hud: Hud
var camera: IsoCamera
var dialogue: DialogueBox
var pause_menu: PauseMenu
var rooms: Array = [] # of {data, built, state, wave, alive: Array, is_boss, side}
var _over := false
var _boss: Enemy
var _portal: Node3D
var _save_timer := 10.0
var _debug_timer := 0.5
var _stuck_timer := 4.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if not Game.in_run():
		# Opened directly (debug): start a run in the first dungeon.
		Game.run = RunLedger.new(Game.save.active_hero, "punso_ng_duwende")
	dungeon_id = Game.run.dungeon_id
	dungeon = Db.dungeon(dungeon_id)
	Lighting.add_to(self, "dungeon", dungeon.get("light", ""))
	_build()

	hero = Hero.new()
	hero.setup(Game.run.class_id)
	hero.position = Vector3(0, 0, rooms[0].built.origin.z - 2.5)
	add_child(hero)
	hero.died.connect(_on_hero_died)
	camera = IsoCamera.new()
	camera.target = hero
	add_child(camera)
	camera.snap()
	hero.camera_yaw = camera.yaw()

	hud = Hud.new()
	add_child(hud)
	hud.bind(hero)
	hud.show_bag(false)
	hud.pause_pressed.connect(_pause)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.retreat_pressed.connect(func(): _finish("retreat"))
	Audio.music("dungeon")

	hud.toast(dungeon.get("name", ""), UiKit.ACCENT, 2.5)
	await get_tree().process_frame
	await dialogue.play_trigger(hero.hero_state(), "enter:" + dungeon_id)


func _build() -> void:
	var t := RoomBuilder.tile()
	var z := 0.0
	var list: Array = dungeon.get("rooms", []).duplicate()
	var boss_room: Dictionary = dungeon.get("boss_room", {"size": [6, 6]}).duplicate()
	boss_room["waves"] = [[{"enemy": dungeon.boss, "count": 1, "boss": true}]]
	list.append(boss_room)
	for i in list.size():
		var data: Dictionary = list[i]
		var has_side: bool = data.get("side_room", {}).has(Game.run.class_id)
		var ox := -RoomBuilder.door_offset(int(data.size[0])) # doors line up on x = 0
		var built := RoomBuilder.build(data, Vector3(ox, 0, z), self, dungeon, {
			"entry": true, "exit": i < list.size() - 1, "side": has_side, "seed": hash(dungeon_id) + i})
		var r := {"data": data, "built": built, "state": "idle", "wave": 0, "alive": [],
			"is_boss": i == list.size() - 1, "side": null}
		if i == 0 and built.entry_door != null:
			built.entry_door.set_open(false, false) # the way you came in stays shut
		rooms.append(r)
		if has_side:
			r.side = _build_side_room(data.side_room[Game.run.class_id], built)
		z -= float(built.depth)
		if i < list.size() - 1:
			RoomBuilder.corridor(self, 0.0, z, z - t * CORRIDOR_TILES, dungeon)
			z -= t * CORRIDOR_TILES


func _build_side_room(side: Dictionary, parent_built: Dictionary) -> Dictionary:
	var t := RoomBuilder.tile()
	var door_z: float = parent_built.origin.z - parent_built.depth * 0.5
	# Align the side room's middle row with the doorway.
	var mid_z := floorf(int(parent_built.depth / t) / 2.0) + 0.5
	door_z = parent_built.origin.z - mid_z * t
	var x0: float = parent_built.origin.x + parent_built.width * 0.5
	RoomBuilder.corridor_x(self, door_z, x0, x0 + t, dungeon)
	var data := {"size": [3, 3], "waves": side.get("waves", []), "decor": side.get("decor", [])}
	# A 3x3 room whose west doorway faces the corridor: build it rotated by placing its
	# origin so its south edge is at door_z + 1.5 tiles and give it an entry on the south.
	var origin := Vector3(x0 + t + t * 1.5, 0, door_z + t * 1.5)
	var built := RoomBuilder.build(data, origin, self, dungeon, {"entry": false, "exit": false, "side": false,
		"seed": 99})
	# Open a gap in its west wall where the corridor arrives (remove the collider there).
	_carve_west_gap(built, door_z)
	return {"data": data, "built": built, "state": "idle", "wave": 0, "alive": [], "is_boss": false,
		"side": null, "is_side": true}


func _carve_west_gap(built: Dictionary, z: float) -> void:
	var left: float = built.origin.x - built.width * 0.5
	# Removes the west wall segment (model + collider) where the corridor arrives.
	for c in built.node.get_children():
		if c is Node3D and absf(c.global_position.x - left) < 0.6 and absf(c.global_position.z - z) < 1.0:
			c.queue_free()


func _physics_process(delta: float) -> void:
	if _over or hero == null:
		return
	Game.run.elapsed += delta
	_save_timer -= delta
	_stuck_timer -= delta
	if _stuck_timer <= 0.0:
		_stuck_timer = 4.0
		_unstick()
	_debug_timer -= delta
	if _debug_timer <= 0.0:
		_debug_timer = 0.5
		_publish_debug()
	if _save_timer <= 0.0:
		_save_timer = 10.0
		Game.persist() # an interrupted run is settled as a retreat from this snapshot
	for r in rooms:
		_check_room(r)
		if r.side != null:
			_check_room(r.side)
	if _portal != null and hero.global_position.distance_to(_portal.global_position) < 1.6:
		_portal = null
		_finish("clear")


func _inside(r: Dictionary) -> bool:
	var b: AABB = r.built.bounds
	var p := hero.global_position
	return p.x > b.position.x + 1.0 and p.x < b.end.x - 1.0 and p.z > b.position.z + 1.0 and p.z < b.end.z - 1.0


func _check_room(r: Dictionary) -> void:
	if r.state != "idle" or not _inside(r):
		return
	if r.data.get("waves", []).is_empty():
		r.state = "cleared"
		return
	r.state = "fighting"
	_set_doors(r, false)
	if r.get("is_side", false):
		_side_story()
	_spawn_wave(r)


func _side_story() -> void:
	await dialogue.play_trigger(hero.hero_state(), "side_room:" + dungeon_id)


func _set_doors(r: Dictionary, open: bool) -> void:
	for k in ["entry_door", "exit_door", "side_door"]:
		var d = r.built.get(k)
		if d != null:
			if k == "entry_door" and is_same(r, rooms[0]):
				continue
			d.set_open(open)


func _spawn_wave(r: Dictionary) -> void:
	var waves: Array = r.data.waves
	var wave: Array = waves[r.wave]
	var points: Array = r.built.spawn_points.duplicate()
	points.shuffle()
	var level := int(dungeon.recommended_level)
	var k := 0
	for entry in wave:
		for n in int(entry.count):
			var p: Vector3 = points[k % points.size()]
			k += 1
			var jitter := Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
			if p.distance_to(hero.global_position) < 4.0:
				p = p + (p - hero.global_position).normalized() * 3.0
			p = _clamp_inside(r, p + jitter)
			var e := Enemy.spawn(self, entry.enemy, p, level, entry.get("elite", false), dungeon)
			r.alive.append(e)
			e.died.connect(_on_enemy_died.bind(r))
			Fx.ring(self, e.global_position, 1.0, Color(0.6, 0.3, 0.5, 0.7), 0.4)
			if entry.get("boss", false):
				_start_boss(e)
	if r.wave > 0:
		hud.toast("Wave %d" % (r.wave + 1), UiKit.MUTED, 1.2)


## Enemies that haven't moved in 4 s while far from the hero (wedged on a prop, or spawned
## inside one) are moved to a free spot in their room, so a room can always be cleared.
func _unstick() -> void:
	for r in rooms + _side_rooms():
		if r.state != "fighting":
			continue
		for e in r.alive:
			if not is_instance_valid(e) or e.dead or e.hidden:
				continue
			var last: Vector3 = e.get_meta("last_pos", Vector3.INF)
			e.set_meta("last_pos", e.global_position)
			if last == Vector3.INF or e.global_position.distance_to(last) > 0.5:
				continue
			if e.distance_to_hero() < 6.0:
				continue
			var pts: Array = r.built.spawn_points
			var best: Vector3 = pts[0]
			var best_d := INF
			for p in pts:
				var d: float = absf(p.distance_to(hero.global_position) - 6.0)
				if d < best_d:
					best_d = d
					best = p
			e.global_position = _clamp_inside(r, best)
			Fx.ring(self, e.global_position, 1.0, Color(0.6, 0.3, 0.5, 0.7), 0.4)


func _side_rooms() -> Array:
	var out: Array = []
	for r in rooms:
		if r.side != null:
			out.append(r.side)
	return out


## Keeps a point at least 1.5 m inside a room's walls.
func _clamp_inside(r: Dictionary, p: Vector3) -> Vector3:
	var b: AABB = r.built.bounds
	return Vector3(clampf(p.x, b.position.x + 1.5, b.end.x - 1.5), 0.0,
		clampf(p.z, b.position.z + 1.5, b.end.z - 1.5))


func _publish_debug() -> void:
	if not OS.has_feature("web"):
		return
	var states: Array = []
	for r in rooms:
		states.append("%s:%d/%d:%d" % [r.state, r.wave, r.data.waves.size(), r.alive.size()])
	var d := {"pos": [snappedf(hero.global_position.x, 0.1), snappedf(hero.global_position.z, 0.1)],
		"rooms": states, "hp": roundi(hero.hp), "level": hero.hero_state().level}
	JavaScriptBridge.eval("window.habulan=" + JSON.stringify(d), true)


func _start_boss(e: Enemy) -> void:
	_boss = e
	hud.show_boss(e.display_name(), e.hp, e.max_hp)
	e.hp_changed.connect(func(hp, mx): hud.set_boss_hp(hp, mx))
	hud.toast(e.display_name(), Color("#ffb3a8"), 2.5)
	camera.shake(0.15, 0.4)


func _on_enemy_died(e: Enemy, r: Dictionary) -> void:
	r.alive.erase(e)
	if e == _boss:
		_on_boss_dead(e)
		return
	if not r.alive.is_empty() or _over:
		return
	r.wave += 1
	if r.wave < r.data.waves.size():
		get_tree().create_timer(0.8, false).timeout.connect(_spawn_wave.bind(r))
		return
	r.state = "cleared"
	_set_doors(r, true)
	hero.refresh_stats()
	hud.toast("Room cleared", UiKit.OK, 1.4)
	Game.persist()
	if r.get("is_side", false):
		var b: Dictionary = r.built
		Chest.spawn(self, b.origin + Vector3(0, 0, -b.depth * 0.5), dungeon)


func _on_boss_dead(e: Enemy) -> void:
	hud.hide_boss()
	for o in get_tree().get_nodes_in_group("enemy"):
		o.die() # summons fall with their master
	var r: Dictionary = rooms[-1]
	r.state = "cleared"
	var center: Vector3 = e.global_position
	if not hero.hero_state().has_cleared(dungeon_id):
		Chest.spawn(self, center + Vector3(2.5, 0, 0), dungeon, true)
		hud.toast("First clear: a bonus chest!", UiKit.OK, 2.5)
	await get_tree().create_timer(1.2, false).timeout
	await dialogue.play_trigger(hero.hero_state(), "boss_defeated:" + dungeon_id)
	_open_portal(center + Vector3(-2.5, 0, -1.0))


func _open_portal(at: Vector3) -> void:
	var p := Node3D.new()
	add_child(p)
	p.global_position = at
	Fx.disc(p, at, 1.3, Color(0.5, 0.8, 1.0, 0.55), 9999.0)
	var l := Label3D.new()
	l.text = "Back to the field"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.pixel_size = 0.01
	l.outline_size = 8
	l.position.y = 2.2
	if Fx.font() != null:
		l.font = Fx.font()
	p.add_child(l)
	Lighting.torch_light(p, at + Vector3(0, 2, 0), Color("#8fd0ff"))
	_portal = p
	hud.toast("Walk into the light to leave. Grab your loot first!", UiKit.ACCENT, 3.0)


func _on_hero_died() -> void:
	hud.set_gameplay_input(false)
	await get_tree().create_timer(1.8, false).timeout
	_finish("death")


func _pause() -> void:
	if not _over:
		pause_menu.open(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not pause_menu.visible and not dialogue.visible:
		_pause()


func _finish(outcome: String) -> void:
	if _over:
		return
	_over = true
	hud.set_gameplay_input(false)
	var result := Game.end_run(outcome)
	if result.is_empty():
		Game.go_overworld()
		return
	Game.last_result = {} # shown here, not again on the overworld
	var rs := ResultScreen.new()
	add_child(rs)
	rs.show_result(result)
	rs.continued.connect(Game.go_overworld)
