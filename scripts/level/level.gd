class_name Level
extends Node3D
## Level scene root: builds a layout, spawns hero / camera / lock-on / HUD / touch / enemies and
## runs checkpoints, death and respawn, fall-out, exit and pause. Launching scenes/level.tscn
## directly loads Game.level_id with Game.selected_hero.

const FADE_TIME := 0.6
## How long the dark screen stays for its tip (any button moves on).
const TIP_TIME := 3.2
const FALL_QUARTERS := 4
## Quarters a checkpoint heals the first time it is reached (1 heart).
const CHECKPOINT_HEAL := 4
const PAUSE_COOLDOWN := 0.25
const SPAWN_LIFT := 0.05
const DROP_SPREAD := 0.6
## Flat distance at which the current objective marker counts as reached.
const OBJECTIVE_REACH := 3.0
## An elite's boss bar shows while the hero is this close.
const ELITE_RANGE := 12.0
const DEFAULT_FLAG_TEXT := "A shortcut opened"
## Enemy brains Level can spawn (spirit_nest and bosses come from their own markers).
const SPAWNABLE: PackedStringArray = ["melee", "flier", "ranged", "boss_aswang", "beetle", "brute", "decoy", "boss_king"]

var layout: LevelLayout = null
var world: Node3D = null
var hero: Hero = null
var follow_cam: FollowCamera = null
var lock_on: LockOn = null
var hud: HUD3D = null
## The control tutorial of a first run of 1-1; null otherwise. It frees itself when over.
var tutorial: Tutorial = null
var touch: TouchControls3D = null
## Hit-stop, camera shake, sparks and the hurt flash (null in a Level built without UI).
var feedback: Feedback = null
var input := HeroInput.new()
var respawn := Transform3D.IDENTITY
var elapsed := 0.0
## This level as one of the six nights, else null.
var night: NightWatch = null
## The practice yard, when this is it: nothing done here counts.
var yard: PracticeYard = null
## Spares phones the drawing nobody can see.
var far_detail: FarDetail = null
var cleared := false
## Marker ids of the hero-only extras collected this run.
var found_extras: PackedStringArray = PackedStringArray()
## What this run produced (finds, kills, time, deaths); Game.finish_level applies it.
var result: LevelResult = null
## Marker id of the last checkpoint reached ("" before the first): the resume record's spot.
var last_checkpoint_id := ""
## The level's `objective` markers in order, and the index of the current one.
var objectives: Array = []
var objective_index := 0
## The NPC dialogue on screen (talk_to), else null.
var dialogue_box: DialogueBox = null
## Tao's cart opened from a stall NPC (a CanvasLayer over the paused level), else null.
var tao_layer: CanvasLayer = null
## Seconds until the Spirit Lantern can be used again.
var _lantern_cd := 0.0
## Objects whose marker has `hidden_until_boss` (the boss arena's heart, key item and exit):
## switched off until the boss dies.
var _held_back: Array[Node] = []
## `elite: true` enemies (boss bar in range).
var _elites: Array[Enemy] = []
## Encounter triggers: [{marker, cell: Vector2i, state: "idle" | "active" | "done"}].
var encounters: Array[Dictionary] = []

var _loaded := false
var _enemies: Node3D = null
var _built: Array[Node] = []
var _dying := false
var _death_t := 0.0
var _death_fading_in := false
var _fade: ColorRect = null
var _tip: Label = null
var _pause_menu: PauseMenu = null
var _clear_panel: CanvasLayer = null
var _pause_cooldown := 0.0
var _swallow_click := false
## The banked clear's summary (Continue shows it in the lobby), and whether Continue ran.
var _clear_summary: Dictionary = {}
var _left := false
## While true (banking spills), finds make no sound and no toast.
var _quiet := false


func _ready() -> void:
	add_to_group("level")
	_ensure_loaded.call_deferred()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ensure_loaded() -> void:
	if _loaded:
		return
	var id := "dev-room"
	var hero_id := "totoy"
	var rec: Dictionary = {}
	var g := get_node_or_null("/root/Game")
	if g != null:
		id = str(g.get("level_id"))
		hero_id = str(g.get("selected_hero"))
		var pending: Variant = g.get("pending_resume")
		if pending is Dictionary and not (pending as Dictionary).is_empty():
			if str((pending as Dictionary).get("level_id", "")) == id:
				rec = (pending as Dictionary).duplicate(true)
			g.set("pending_resume", {})
	load_level(id, hero_id, rec)


## Builds level `id` with `hero_id`. `resume` (a save.resume record: {level_id, hero_id,
## checkpoint_id, quarters, result}) brings a run back: the result and its finds, the hero at
## that checkpoint with those hearts; markers the run already took are not rebuilt.
func load_level(id: String, hero_id: String, resume: Dictionary = {}) -> void:
	_load(LevelLayout.parse(PracticeYard.data() if id == PracticeYard.LEVEL else Db.level(id)), id, hero_id, resume)


## Builds a level straight from its JSON dictionary (tests and dev rooms).
func load_data(data: Dictionary, hero_id: String) -> void:
	_load(LevelLayout.parse(data), str(data.get("id", "")), hero_id, {})


func _load(l: LevelLayout, id: String, hero_id: String, resume: Dictionary) -> void:
	_clear()
	result = LevelResult.make(id, hero_id)
	var rd: Variant = resume.get("result", {})
	if rd is Dictionary and not (rd as Dictionary).is_empty():
		result = LevelResult.from_dict(rd)
		result.level_id = id
		result.hero_id = hero_id
		result.outcome = "in_progress"
	layout = l
	if in_yard():
		result = null  # no finds, kills or clear to keep
	Audio.music("stage")  # the lobby plays "lobby"; music stays off headless
	for e in LayoutValidator.validate(layout):
		push_error("Level '%s': %s" % [id, e])
	world = LevelBuilder.build(layout)
	_skip_used_markers(world, _save())
	_hold_back_boss_rewards()
	_own(world)
	LevelBuilder.bake_nav(world)
	_add_lighting()
	_spawn_hero(hero_id)
	_spawn_enemies()
	_wire_objects()
	_wire_puzzles()
	_add_ui()
	_add_ambience()
	_wire_encounters()
	for k in kinds_to_come():
		EnemyLook.make_ready(k)
	for p in WorldPacks.all():
		p.on_level_ready(self)
	if not resume.is_empty():
		_apply_resume(resume)
	_start_tutorial(resume)
	_loaded = true
	_start_night()
	_start_yard()
	_play_intro()
	far_detail = FarDetail.new()
	far_detail.setup(self)
	_own(far_detail)
	if feedback != null and follow_cam != null:
		feedback.world_pack = WorldPacks.of_level(layout.id)
		feedback.warm_up(follow_cam.camera)


## One of the six nights (Game.nights): the hearts left from the night before, and the clock.
func _start_night() -> void:
	night = null
	if Game.nights == null or layout == null or Game.nights.level_id() != layout.id:
		return
	night = NightWatch.new()
	night.setup(self, Game.nights)
	_own(night)


func in_yard() -> bool:
	return layout != null and layout.id == PracticeYard.LEVEL


func _start_yard() -> void:
	yard = null
	if in_yard():
		yard = PracticeYard.new()
		yard.setup(self)
		_own(yard)


## A first-time player's first 1-1 teaches the controls (Tutorial decides; it can be skipped).
func _start_tutorial(resume: Dictionary) -> void:
	tutorial = Tutorial.start_for(self, _save(), str(resume.get("checkpoint_id", "")) != "")
	if tutorial != null:
		_own(tutorial)


## The level's `intro_dialogue`, once per save (save.seen) when the level first loads.
func _play_intro() -> void:
	if follow_cam != null:
		follow_cam.place(layout)
	if hero != null and hero.figure != null:
		hero.figure.pose_now()
	var id := str(layout.data.get("intro_dialogue", "")) if layout != null else ""
	var s := _save()
	if id == "" or night != null or s == null or s.seen.has(id) or not Db.dialogue().has(id):
		return
	if play_dialogue(id) == null:
		return  # not shown (not in the tree yet, or another dialogue is open): try next load
	s.seen[id] = true
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("persist"):
		g.call("persist")


## The Game autoload's save, or null (no autoload).
func _save() -> SaveGame:
	var g := get_node_or_null("/root/Game")
	if g == null:
		return null
	var s: Variant = g.get("save")
	return s if s is SaveGame else null


## Markers already used up: one-time ones from an earlier run (Campaign.is_taken) and, on a
## resume, everything the resumed run took (result.taken). Chests are built open and empty;
## heart containers, folklore pages and hero extras are left out.
func _skip_used_markers(root: Node3D, save: SaveGame) -> void:
	if layout == null:
		return
	var taken := result.taken if result != null else PackedStringArray()
	var objects := root.get_node("Objects")
	for obj in objects.get_children():
		if obj is Chest:
			var cid := (obj as Chest).marker_id
			if taken.has(cid) or Campaign.is_taken(save, layout.id, cid):
				(obj as Chest).set_emptied()
		elif obj is Pickup and (obj as Pickup).marker_id != "":
			var pid := (obj as Pickup).marker_id
			if taken.has(pid) or Campaign.is_taken(save, layout.id, pid):
				objects.remove_child(obj)
				obj.queue_free()
		elif obj is ExtraPickup and taken.has((obj as ExtraPickup).marker_id):
			objects.remove_child(obj)
			obj.queue_free()
		elif obj is QuestItem:
			var qid := (obj as QuestItem).marker_id
			if taken.has(qid) or Campaign.is_taken(save, layout.id, qid):
				objects.remove_child(obj)
				obj.queue_free()
		elif obj is Trap:
			var tid := (obj as Trap).marker_id
			if taken.has(tid) or Campaign.is_taken(save, layout.id, tid):
				(obj as Trap).set_disarmed()
		elif obj is ToolPickup and taken.has((obj as ToolPickup).marker_id):
			(obj as ToolPickup).set_taken()
		elif obj is Glowbug and (taken.has((obj as Glowbug).marker_id) or Campaign.is_taken(save, layout.id, (obj as Glowbug).marker_id)):
			(obj as Glowbug).set_caught()


## A resumed run: its extras and time, the hero at the record's checkpoint (lit) with the
## saved hearts (plus any heart container found in the run).
func _apply_resume(rec: Dictionary) -> void:
	if result != null:
		found_extras = PackedStringArray(result.extras)
		elapsed = result.time
		hero.vitals.max_quarters += result.containers * Profile.CONTAINER_QUARTERS
	var cp_id := str(rec.get("checkpoint_id", ""))
	var cp: Node = world.get_node("Objects").get_node_or_null(NodePath(cp_id)) if cp_id != "" else null
	if cp is Checkpoint:
		var c := cp as Checkpoint
		c.activate()
		last_checkpoint_id = cp_id
		var at := c.global_position if c.is_inside_tree() else c.position
		respawn = Transform3D(respawn.basis, at)
		hero.position = at + Vector3.UP * SPAWN_LIFT
		hero.last_safe = at
		hero.last_ground_y = at.y
		hero.velocity = Vector3.ZERO
		if follow_cam != null and follow_cam.is_inside_tree():
			follow_cam.snap()
	var q := int(rec.get("quarters", hero.vitals.max_quarters))
	hero.vitals.quarters = clampi(q if q > 0 else hero.vitals.max_quarters, 1, hero.vitals.max_quarters)


## The save.resume record of this run right now: the last checkpoint, the hearts, the result.
func resume_record() -> Dictionary:
	if result == null or layout == null or hero == null:
		return {}
	result.time = elapsed
	var q := hero.vitals.quarters
	return {
		"level_id": layout.id, "hero_id": hero.hero_id, "checkpoint_id": last_checkpoint_id,
		"quarters": q if q > 0 else hero.vitals.max_quarters, "result": result.to_dict(),
	}


## Autosave: writes the resume record (Game.write_resume persists it). Not after a clear.
func _write_resume() -> void:
	if cleared or result == null or night != null:
		return
	var rec := resume_record()
	var g := get_node_or_null("/root/Game")
	if not rec.is_empty() and g != null and g.has_method("write_resume"):
		g.call("write_resume", rec)


func _own(n: Node) -> void:
	add_child(n)
	_built.append(n)


func _clear() -> void:
	for n in _built:
		if is_instance_valid(n):
			# queue_free is deferred: switch the old navmesh off now so a reload never has two
			# overlapping regions on the map (Godot reports those as edge errors).
			for region in n.find_children("*", "NavigationRegion3D", true, false):
				(region as NavigationRegion3D).enabled = false
			if n is NavigationRegion3D:
				(n as NavigationRegion3D).enabled = false
			# Detach now so the rebuilt "World", "Enemies", "Hero"... get their own names back
			# (a node still waiting for queue_free would push the new one to "Enemies2").
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
	_built.clear()
	for n in [dialogue_box, tao_layer]:
		if n != null and is_instance_valid(n):
			n.queue_free()
			if is_inside_tree():
				get_tree().paused = false
	dialogue_box = null
	tao_layer = null
	_lantern_cd = 0.0
	_dying = false
	cleared = false
	elapsed = 0.0
	found_extras = PackedStringArray()
	hero = null
	feedback = null
	_left = false
	_clear_summary = {}


# --- building ----------------------------------------------------------------------------

func _add_lighting() -> void:
	var mood := Moods.of(layout)
	if not mood.is_empty():
		for n in WorldSky.build(mood):
			_own(n)
		return
	# Dev rooms: plain, dark and cheap.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d0b16")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#2a2f4a")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#151a2a")
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 45.0
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	_own(we)
	var moon := DirectionalLight3D.new()
	moon.name = "moon"
	moon.light_color = Color("#b8c4ff")
	moon.light_energy = 0.9
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	_own(moon)


## Fireflies, leaves, birds, watching eyes and the night's sounds (themed levels only).
func _add_ambience() -> void:
	var mood := Moods.of(layout)
	Audio.ambience(mood.get("beds", {}))
	Audio.fight("")
	Audio.echo(layout.base_theme() == "burrow" or layout.base_theme() == "shrine")
	if mood.is_empty():
		return
	var amb := Ambience.new()
	amb.name = "Ambience"
	amb.setup(layout, mood, hero)
	_own(amb)


func _marker_pos(m: Dictionary) -> Vector3:
	var at: Array = m.get("at", [0, 0])
	var col := int(floorf(float(at[0])))
	var row := int(floorf(float(at[1])))
	var fh := LevelBuilder.floor_height(layout.cell_at(col, row))
	return layout.world_pos(col, row, float(fh))


func _spawn_hero(hero_id: String) -> void:
	var start: Dictionary = {}
	var starts := layout.markers_of("start")
	if not starts.is_empty():
		start = starts[0]
	var pos := Vector3(layout.cell, 0.0, layout.cell)
	var yaw := 0.0
	if not start.is_empty():
		pos = _marker_pos(start)
		yaw = deg_to_rad(float(start.get("facing", 0.0)))
	hero = Hero.new()
	hero.name = "Hero"
	hero.position = pos + Vector3.UP * SPAWN_LIFT
	hero.rotation.y = yaw
	hero.facing = yaw
	_own(hero)
	hero.setup(hero_id, layout, _loadout_for(hero_id))
	hero.input = input
	hero.last_safe = pos
	hero.died.connect(_begin_death)
	hero.hurt.connect(_on_hero_hurt)
	respawn = Transform3D(Basis(Vector3.UP, yaw), pos)
	follow_cam = FollowCamera.new()
	follow_cam.target = hero
	follow_cam.yaw = yaw
	_own(follow_cam)
	lock_on = LockOn.new()
	_own(lock_on)
	lock_on.setup(hero, follow_cam)


## Game.profile_loadout(hero_id) when the Game autoload is there; null otherwise (the Hero
## then uses Loadout.default).
func _loadout_for(hero_id: String) -> Loadout:
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("profile_loadout"):
		var lo: Variant = g.call("profile_loadout", hero_id)
		if lo is Loadout:
			return lo
	return null


## Who calls whom into a fight.
const CALLS := {"duwende_king": ["tin_soldier"], "root_guardian": ["bark_mask"], "hari": ["shadow_guard"]}


## The kinds that aren't here yet but may come: called by those that are, or let out by a dark seal.
func kinds_to_come() -> PackedStringArray:
	var here := {}
	for m: Dictionary in layout.markers_of("enemy"):
		here[str(m.get("kind", ""))] = true
	var out := PackedStringArray()
	for m: Dictionary in layout.all_markers():
		var called: Array = CALLS.get(str(m.get("kind", "")), []) if str(m.get("type", "")) == "enemy" else []
		var foes: Variant = m.get("foes", [])
		for wave in (foes if foes is Array else []):
			called = called + (wave if wave is Array else [])
		for k in called:
			if not here.has(str(k)) and not out.has(str(k)) and not Db.enemy(str(k)).is_empty():
				out.append(str(k))
	return out


func _spawn_enemies() -> void:
	_elites.clear()
	_enemies = Node3D.new()
	_enemies.name = "Enemies"
	_own(_enemies)
	for item in layout.markers_of("enemy"):
		var m: Dictionary = item
		var e := spawn_enemy(str(m.get("kind", "forest_imp")), _marker_pos(m) + Vector3.UP * SPAWN_LIFT)
		e.name = str(m.get("id", "enemy"))
		if e.has_method("configure"):
			e.call("configure", m)
		if bool(m.get("elite", false)):
			e.mark_elite()
			_elites.append(e)


## Spawns one enemy of `kind` at world `pos`, picking its class by the definition's `brain`
## (melee Enemy, flier Bat, ranged Wisp). An unknown kind warns and becomes a forest imp.
func spawn_enemy(kind: String, pos: Vector3) -> Enemy:
	var k := kind
	if Db.enemy(k).is_empty() or not can_spawn(str(Db.enemy(k).get("brain", "melee"))):
		push_warning("Level '%s': unknown enemy kind '%s', using forest_imp." % [layout.id if layout else "", k])
		k = "forest_imp"
	var e: Enemy = _new_enemy(str(Db.enemy(k).get("brain", "melee")))
	e.name = k
	e.setup(k)
	e.target = hero
	if _enemies == null or not is_instance_valid(_enemies):
		_enemies = Node3D.new()
		_enemies.name = "Enemies"
		_own(_enemies)
	e.position = pos  # the holder sits at the level origin
	_enemies.add_child(e, true)
	if far_detail != null and is_instance_valid(far_detail):
		far_detail.adopt(e)
	e.died.connect(_on_enemy_died.bind(e))
	return e


static func can_spawn(brain: String) -> bool:
	if SPAWNABLE.has(brain):
		return true
	var e := WorldPacks.make_enemy(brain)
	if e == null:
		return false
	e.free()  # a freed object also equals null, so the answer comes first
	return true


func _new_enemy(brain: String) -> Enemy:
	var made := WorldPacks.make_enemy(brain)
	if made != null:
		return made
	match brain:
		"flier":
			return Bat.new()
		"ranged":
			return Wisp.new()
		"boss_aswang":
			return Aswang.new()
		"beetle":
			return CrystalBeetle.new()
		"brute":
			return TunnelBrute.new()
		"decoy":
			return DecoySpirit.new()
		"boss_king":
			return DuwendeKing.new()
		_:
			return Enemy.new()


func _wire_objects() -> void:
	var water := world.get_node_or_null("Geometry/Water")
	if water is WaterZone:
		(water as WaterZone).body_entered.connect(_on_water)
	for obj in world.get_node("Objects").get_children():
		if obj is Checkpoint:
			(obj as Checkpoint).reached.connect(_on_checkpoint.bind(obj))
		elif obj is LevelExit:
			(obj as LevelExit).reached.connect(_on_exit)
		elif obj is SpiritNest:
			(obj as SpiritNest).active_changed.connect(_on_nest_changed.bind(obj))


## Gives each gate the sources whose links end at it, and tells extras who is playing.
func _wire_puzzles() -> void:
	var objects := world.get_node("Objects")
	var by_id: Dictionary = {}
	for obj in objects.get_children():
		by_id[str(obj.name)] = obj
		if obj is ExtraPickup:
			(obj as ExtraPickup).refresh_for(hero.hero_id)
	for link in layout.links:
		var pair: Array = link
		var src: Variant = by_id.get(str(pair[0]))
		var dst: Variant = by_id.get(str(pair[1]))
		if dst is Node and (dst as Node).has_method("add_source") and src is Node and (src as Node).has_method("is_active"):
			(dst as Node).call("add_source", src)
	# Shortcuts: a gate whose save flag is set starts open (a replay's short walk). A gate that
	# needs an item is open when it is owned, else locked.
	var s := _save()
	for obj in objects.get_children():
		if not obj is Gate:
			continue
		var gate := obj as Gate
		if gate.flag != "" and s != null and s.flags.has(gate.flag):
			gate.hold_open(true)
		if gate.requires_item != "":
			if s != null and s.upgrades.has(gate.requires_item):
				gate.hold_open(true)
			else:
				gate.set_locked(true)


## A switch's `sets_flag`: kept on the result (written to save.flags on any outcome). The
## toast is the switch's `flag_text`, else DEFAULT_FLAG_TEXT.
func set_flag(flag: String, text := "") -> void:
	if result == null or flag == "" or result.flags.has(flag):
		return
	result.set_flag(flag)
	_toast(text if text != "" else DEFAULT_FLAG_TEXT)


## Records a collected hero-only extra (and its reward, paid at level end the first time it
## is ever found) and shows a toast.
func collect_extra(marker_id: String, reward: Dictionary = {}) -> void:
	if found_extras.has(marker_id):
		return
	found_extras.append(marker_id)
	if result != null:
		result.add_extra(marker_id, reward)
		result.mark_taken(marker_id)
	if hud != null:
		var who := str(Db.hero_def(hero.hero_id).get("name", hero.hero_id)) if hero != null else ""
		hud.toast("Found: %s extra" % who)


# --- finds, kills and drops ------------------------------------------------------------------

## A Pickup was touched: record it on the result and toast it (`quiet`: neither sound nor toast).
func collect_pickup(p: Pickup, quiet := false) -> void:
	if result == null or p == null:
		return
	var was_quiet := _quiet
	_quiet = quiet or _quiet
	_collect_pickup(p)
	_quiet = was_quiet


func _collect_pickup(p: Pickup) -> void:
	if not _quiet:
		if p.kind == "gold":
			Audio.sfx("coin")
		elif p.kind == "folklore":
			Audio.sfx("page")
		else:
			Audio.sfx("pickup")
	if p.kind == "folklore":
		result.add_folklore(p.page)
		_toast("Found a folklore page")
	elif p.kind == "secret":
		result.add_secret(p.secret_id if p.secret_id != "" else p.marker_id)
		_toast("Secret found!")
	elif p.kind == "key_item":
		grant_key_item(p.item)
	else:
		result.add_find(p.kind, p.amount)
		if p.kind == "heart_container" and hero != null:
			hero.vitals.max_quarters += Profile.CONTAINER_QUARTERS
			hero.vitals.heal(Profile.CONTAINER_QUARTERS)
		_toast(find_text(p.kind, p.amount))
	if p.marker_id != "":
		result.mark_taken(p.marker_id)
		result.add_opened(p.marker_id)
		if p.secret:
			result.add_secret(p.marker_id)
	if p.after_dialogue != "":
		play_dialogue(p.after_dialogue)


## Plays dialogue `id` over the paused level (the box frees itself). Returns the box.
func play_dialogue(id: String) -> DialogueBox:
	if not Db.dialogue().has(id) or not is_inside_tree():
		return null
	if dialogue_box != null and is_instance_valid(dialogue_box):
		return null
	if touch != null:
		touch.release_all()
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "Dialogue"
	add_child(dialogue_box)
	dialogue_box.finished.connect(_on_dialogue_done, CONNECT_ONE_SHOT)
	dialogue_box.play_id(id)
	return dialogue_box


func _on_dialogue_done() -> void:
	if dialogue_box != null and is_instance_valid(dialogue_box):
		dialogue_box.queue_free()
	dialogue_box = null
	_pause_cooldown = PAUSE_COOLDOWN


## A key item (shrine key, Spirit Lantern): owned at once (save.upgrades) and on the result;
## gates that need it unlock and the lantern's quick entry appears.
func grant_key_item(item: String) -> void:
	if item == "":
		return
	var s := _save()
	if s != null:
		s.upgrades[item] = true
	if result != null:
		result.add_key_item(item)
	if world != null:
		for obj in world.get_node("Objects").get_children():
			if obj is Gate and (obj as Gate).requires_item == item:
				(obj as Gate).set_locked(false)
				(obj as Gate).hold_open()
	_toast("Got: %s" % item.replace("_", " ").capitalize())
	_refresh_quick()
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("persist"):
		g.call("persist")


## A chest was opened: remembered so a resumed level keeps it open. A quest item inside
## (`item`) counts at once.
func chest_opened(c: Chest) -> void:
	if result == null or c == null:
		return
	result.mark_taken(c.marker_id)
	result.add_opened(c.marker_id)
	if c.secret:
		result.add_secret(c.marker_id)
	if c.item != "":
		_quest_item_found(c.item, c.item.replace("_", " ").capitalize())


# --- NPCs and in-level quests -----------------------------------------------------------------

## A quest item was touched: recorded (one-time through save.opened) and its quest advanced.
func collect_quest_item(q: QuestItem) -> void:
	if result == null or q == null:
		return
	result.mark_taken(q.marker_id)
	result.add_opened(q.marker_id)
	Audio.sfx("pickup")
	_quest_item_found(q.item, q.display_name)


func _quest_item_found(item: String, shown: String) -> void:
	result.add_quest_item(item)
	_quest_event({"type": "collect_item", "item": item})
	_toast("Found: %s" % shown)


## A trap finished disarming: counted under its target and its quest advanced.
func trap_disarmed(t: Trap) -> void:
	if result == null or t == null:
		return
	result.mark_taken(t.marker_id)
	result.add_opened(t.marker_id)
	result.add_interact(t.target)
	_quest_event({"type": "interact", "target": t.target, "count": 1})
	_toast("Trap disarmed")


## A tool or lift crystal was picked up: kept for a resumed run (its links do the rest).
func collect_tool(t: ToolPickup) -> void:
	if result == null or t == null:
		return
	result.mark_taken(t.marker_id)
	Audio.sfx("pickup")
	_toast("Got: %s" % t.display_name)


func catch_glowbug(b: Glowbug) -> void:
	if result == null or b == null:
		return
	result.mark_taken(b.marker_id)
	result.add_opened(b.marker_id)
	result.add_interact(b.target)
	Audio.sfx("pickup", 1.3)
	_quest_event({"type": "interact", "target": b.target, "count": 1})
	_toast("Caught a glowbug")


## Through a root tunnel: out at the other end behind a quick blink of dark.
func use_tunnel(t: RootTunnel) -> void:
	if hero == null or t == null or _dying or cleared or hero.state == Hero.State.DEAD:
		return
	hero._release_kit_holds()
	hero.velocity = Vector3.ZERO
	hero.global_position = t.exit_pos + Vector3.UP * SPAWN_LIFT
	hero.last_ground_y = t.exit_pos.y
	hero.last_safe = t.exit_pos
	lock_on.release()
	follow_cam.snap()
	Audio.sfx("dodge", 0.7)
	if _fade != null:
		_fade.color.a = 1.0
		create_tween().tween_property(_fade, "color:a", 0.0, 0.5)


## In-level quest progress goes to the save at once (persisted), so talking to the NPC in
## the same run can pay it out.
## One `interact` step for quests whose goal targets `target` (a bell, hoofprints).
func quest_interact(target: String) -> void:
	_quest_event({"type": "interact", "target": target, "count": 1})


func _quest_event(ev: Dictionary) -> void:
	var s := _save()
	if s == null or layout == null or Db.DEV_LEVELS.has(layout.id):
		return
	QuestBook.record_event(s, ev)
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("persist"):
		g.call("persist")


## Talking to an NPC: its dialogue (the `<dialogue>_claimed` lines when it has a quest to pay
## out), then _after_talk. The dialogue pauses the tree. Refused mid-fight (Npc.can_talk).
func talk_to(npc: Npc) -> void:
	if npc == null or dialogue_box != null or tao_layer != null or _dying or cleared:
		return
	if not npc.can_talk():
		return
	if touch != null:
		touch.release_all()
	var id := npc.dialogue
	var s := _save()
	if s != null:
		for q in npc.claims:
			var st := QuestBook.state(s, q)
			if st.done and not st.claimed and Db.dialogue().has(id + "_claimed"):
				id += "_claimed"
				break
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "NpcDialogue"
	add_child(dialogue_box)
	dialogue_box.finished.connect(_after_talk.bind(npc), CONNECT_ONE_SHOT)
	dialogue_box.play_id(id)


## After the lines: offered quests are accepted, finished ones paid (with a toast), and a Tao
## stall opens his cart.
func _after_talk(npc: Npc) -> void:
	if dialogue_box != null and is_instance_valid(dialogue_box):
		dialogue_box.queue_free()
	dialogue_box = null
	if npc == null or not is_instance_valid(npc):
		return
	var s := _save()
	var lines: PackedStringArray = []
	if s != null:
		for q in npc.offers:
			if QuestBook.accept(s, q):
				lines.append("New quest: %s" % str(QuestBook.def(q).get("title", q)))
		for q in npc.claims:
			var r := QuestBook.claim(s, q)
			if not r.is_empty():
				Audio.sfx("quest_done")
				lines.append("Quest complete: %s  %s" % [str(QuestBook.def(q).get("title", q)), reward_text(r)])
		# Carrying something for this villager (Npc.receives): handing it over is the quest.
		if npc.receives != "" and not npc.receives_quest.is_empty():
			var rs := QuestBook.state(s, npc.receives_quest)
			if bool(rs.get("accepted", false)) and not bool(rs.get("done", false)):
				if result != null:
					result.add_interact(npc.receives)
				_quest_event({"type": "interact", "target": npc.receives, "count": 1})
				lines.append("Delivered: %s" % npc.receives.capitalize())
		if not lines.is_empty():
			var g := get_node_or_null("/root/Game")
			if g != null and g.has_method("persist"):
				g.call("persist")
	if not lines.is_empty():
		if hud != null:
			hud.toast("   ".join(lines), 3.5)
	_update_objective()
	if npc.tao_stall:
		open_tao()


## "+60 gold  +Heart charm" for a quest reward.
static func reward_text(r: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in r:
		var key := str(k)
		if key == "levels_gained":
			continue
		if key == "charm":
			parts.append("+%s" % str(Db.charms().get(str(r[k]), {}).get("name", r[k])))
		else:
			parts.append("+%d %s" % [int(r[k]), key.replace("_", " ")])
	return "  ".join(parts)


## Tao's cart over the paused level (a stall NPC). Close resumes play.
func open_tao() -> TaoPanel:
	var s := _save()
	if s == null or tao_layer != null:
		return null
	tao_layer = CanvasLayer.new()
	tao_layer.name = "TaoStall"
	tao_layer.layer = 35
	tao_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := TaoPanel.new()
	panel.setup(s)
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var frame := PanelFrame.make("Misteryosong Tao", panel, view, 900.0, 560.0)
	frame.closed.connect(close_tao)
	tao_layer.add_child(frame)
	add_child(tao_layer)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	frame.close_button.grab_focus.call_deferred()
	return panel


func close_tao() -> void:
	if tao_layer != null and is_instance_valid(tao_layer):
		tao_layer.queue_free()
	tao_layer = null
	get_tree().paused = false
	_pause_cooldown = PAUSE_COOLDOWN
	_refresh_quick()


## "+3 gold", "+1 wood", "Heart piece!".
static func find_text(kind: String, n: int) -> String:
	match kind:
		"heart_piece":
			return "Heart piece!"
		"heart_container":
			return "Heart container!"
		"metal_scraps":
			return "+%d metal scraps" % n
		"spirit_dust":
			return "+%d spirit dust" % n
		"crystal_shards":
			return "+%d crystal shards" % n
		"sacred_sap":
			return "+%d sacred sap" % n
		"echo_fragments":
			return "+%d echo fragments" % n
	return "+%d %s" % [n, kind]


func _toast(text: String) -> void:
	if hud != null and not _quiet:
		hud.toast(text)


func _on_hero_hurt(quarters: int) -> void:
	if result != null:
		result.damage_taken_q += maxi(0, quarters)


## Kill counted (bestiary and XP), then its drops spill where it fell.
func _on_enemy_died(e: Enemy) -> void:
	_fight_kills += 1
	if in_yard() and is_instance_valid(e) and hero != null and hero.kit != null:
		hero.kit.on_kill(e)
	if result == null or not is_instance_valid(e):
		return
	var def := Db.enemy(e.kind)
	result.add_kill(e.kind, int(def.get("xp", 1)))
	if hero != null and hero.kit != null:
		hero.kit.on_kill(e)
	_spill(LevelResult.roll_drops(def, Game.rng), _ground_below(e.global_position))
	if LayoutValidator.is_boss(e.kind):
		if night != null:
			night.boss_down()
		else:
			release_boss_rewards()


## Switches off the objects whose marker has `hidden_until_boss` (heart, key item, exit), so
## they appear only when the boss dies; markers already used up were left out before this.
func _hold_back_boss_rewards() -> void:
	_held_back.clear()
	if world == null:
		return
	for obj in world.get_node("Objects").get_children():
		var m: Dictionary = layout.marker(str(obj.name))
		if bool(m.get("hidden_until_boss", false)):
			(obj as Node3D).visible = false
			obj.process_mode = Node.PROCESS_MODE_DISABLED
			_held_back.append(obj)


## The boss is down: its rewards and the exit appear. A replay that already took the heart
## and key item shows only the exit.
func release_boss_rewards() -> void:
	for obj in _held_back:
		if is_instance_valid(obj):
			(obj as Node3D).visible = true
			obj.process_mode = Node.PROCESS_MODE_INHERIT
	_held_back.clear()
	if hud != null:
		hud.hide_boss()


func boss_rewards_held() -> bool:
	return not _held_back.is_empty()


## A beaten nest: XP, a kill, and its fixed loot.
func _on_nest_changed(on: bool, nest: SpiritNest) -> void:
	if not on or result == null or not is_instance_valid(nest):
		return
	var def := Db.enemy(nest.kind)
	result.add_kill(nest.kind, int(def.get("xp", LevelResult.NEST_XP)))
	_spill(LevelResult.roll_drops(def, Game.rng), _ground_below(nest.global_position))


## Every spilled Pickup (a chest's contents or an enemy's drop: no marker) still lying in the
## level goes to the result now, quietly, so a run that ends (clear, quit, death respawn) never
## loses an opened chest's loot. Returns how many were banked.
func bank_spills() -> int:
	if world == null or result == null or not is_instance_valid(world):
		return 0
	var n := 0
	for obj in world.get_node("Objects").get_children():
		var p := obj as Pickup
		if p != null and p.marker_id == "" and not p.is_taken():
			p.collect(true)
			n += 1
	return n


## Ends the run's result: the spills banked, the outcome and time set. Returns it (null when it
## was already taken: a double press).
func take_result(outcome: String) -> LevelResult:
	if result == null:
		return null
	bank_spills()
	var r := result
	result = null
	r.outcome = outcome
	r.time = elapsed
	return r


## Pickups for `finds` ({kind: n}) on a small ring around `at`, in the level's Objects.
func _spill(finds: Dictionary, at: Vector3) -> void:
	if world == null or finds.is_empty():
		return
	var objects := world.get_node("Objects")
	var i := 0
	for k in finds:
		var p := Pickup.new()
		p.setup(str(k), int(finds[k]))
		p.name = "drop_%s" % str(k)
		objects.add_child(p, true)
		var a := TAU * float(i) / float(finds.size())
		p.global_position = at + Vector3(cos(a), 0.0, sin(a)) * (DROP_SPREAD if finds.size() > 1 else 0.0)
		i += 1


## The floor under `p` (fliers drop their loot to the ground), else `p` itself.
func _ground_below(p: Vector3) -> Vector3:
	if not is_inside_tree():
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p


func _add_ui() -> void:
	hud = HUD3D.new()
	_own(hud)
	hud.setup(hero, lock_on, follow_cam.camera)
	feedback = Feedback.new()
	feedback.camera = follow_cam.camera
	_own(feedback)
	objectives = sorted_objectives(layout)
	objective_index = 0
	_update_objective()
	var labels := button_labels()
	touch = TouchControls3D.new(str(labels.get("guard", "Guard")), str(labels.get("skill", "Skill")))
	_own(touch)
	touch.touch_mode_changed.connect(func(active: bool) -> void: lock_on.touch_active = active)
	_refresh_quick()
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = 30
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_tip = UiKit.label("", 34, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tip.offset_left = 180.0
	_tip.offset_right = -180.0
	_fade.add_child(_tip)
	_own(layer)


# --- combat feedback (kits and enemies call these; no Feedback node means no effect) ----------

func hit_stop(seconds: float) -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.hit_stop(seconds)


func shake(amplitude: float) -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.shake(amplitude)


func sparks(pos: Vector3, colour: Color) -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.sparks(pos, colour)


func impact(pos: Vector3, colour: Color, size: float) -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.impact(pos, colour, size)


func dust(pos: Vector3, count: int, spread := 1.1) -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.dust(pos, count, spread)


func hurt_flash() -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.hurt_flash()


# --- per-frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not _loaded or hero == null:
		return
	_pause_cooldown = maxf(0.0, _pause_cooldown - delta)
	if not cleared:
		elapsed += delta
	input.poll(touch)
	if _swallow_click:
		# The click that captured the mouse must not also swing.
		input.pressed["attack_light"] = false
		input.held["attack_light"] = false
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_swallow_click = false
	if not _dying and not cleared:
		hero.input = input
		_handle_input_actions()
	touch.has_lock = lock_on.target != null
	follow_cam.aim = hero.is_aiming()
	touch.interact_visible = hero.interact_target != null
	touch.interact_label = _interact_label()
	if _dying:
		_tick_death(delta)
		return
	if hero.vitals.is_dead():
		_begin_death()
		return
	if hero.global_position.y < layout.kill_y:
		_fall_out()
	if _lantern_cd > 0.0:
		_lantern_cd = maxf(0.0, _lantern_cd - delta)
		if _lantern_cd <= 0.0:
			_refresh_quick()
	_tick_objective()
	_tick_encounters()
	_tick_boss_bar()
	_tick_fight(delta)


# --- fight music ------------------------------------------------------------------------------

const FIGHT_RANGE := 15.0
const FIGHT_HOLD := 3.0
var _fight_check := 0.0
var _fight_hold := 0.0
var _fight_kills := 0


## The drums come in while an awake foe is near, and stay FIGHT_HOLD s after the last one. A won
## fight ends on a gong; running away just lets them fade.
func _tick_fight(delta: float) -> void:
	_fight_hold = maxf(0.0, _fight_hold - delta)
	_fight_check -= delta
	if _fight_check > 0.0:
		return
	_fight_check = 0.25
	var kind := fight_near()
	var was := Audio.fight_kind()
	if kind != "":
		_fight_hold = FIGHT_HOLD
		if was == "":
			Audio.sfx("fight_start")
		if was != "boss":
			Audio.fight(kind)
	elif was != "" and (_fight_hold <= 0.0 or not _foe_near):
		if not _foe_near and _fight_kills > 0:
			Audio.sfx("fight_won")
		_fight_kills = 0
		Audio.fight("")


## Any living foe within FIGHT_RANGE at the last fight_near(), awake or not.
var _foe_near := false


## "boss", "fight" or "": who is awake and after the hero near by.
func fight_near() -> String:
	_foe_near = false
	var out := ""
	if hero == null or cleared or hero.state == Hero.State.DEAD:
		return out
	for n in get_tree().get_nodes_in_group("enemies"):
		if not n is Node3D or n is StrawDummy or not n.has_method("is_alive") or not bool(n.call("is_alive")):
			continue
		var boss := n is Enemy and LayoutValidator.is_boss((n as Enemy).kind)
		if (n as Node3D).global_position.distance_to(hero.global_position) > (FIGHT_RANGE * 2.0 if boss else FIGHT_RANGE):
			continue
		_foe_near = true
		if n.has_method("state") and ["idle", "dead"].has(str(n.call("state"))) and not boss:
			continue
		if boss and str(n.call("state")) == "idle":
			continue
		if boss:
			return "boss"
		out = "fight"
	return out


# --- objective, quick slots, boss bar ---------------------------------------------------------

## The objective line: the current objective marker's text, else the main quest set in this
## level, else the level's `objective` key, else "Find the exit". The compass points at the
## current marker.
func current_objective_text() -> String:
	if objective_index < objectives.size():
		var t := str((objectives[objective_index] as Dictionary).get("text", ""))
		if t != "":
			return t
	var q := _main_quest_text()
	if q != "":
		return q
	if layout != null and layout.objective != "":
		return layout.objective
	return "Find the exit"


func _main_quest_text() -> String:
	var s := _save()
	if s == null or layout == null:
		return ""
	for e in QuestBook.journal(s):
		var d: Dictionary = e
		if str(d.kind) != "main" or bool(d.done):
			continue
		var g: Variant = QuestBook.def(str(d.id)).get("goal", {})
		if g is Dictionary and str((g as Dictionary).get("level", "")) == layout.id:
			return str(d.text)
	return ""


func _update_objective() -> void:
	if hud == null:
		return
	hud.set_objective(current_objective_text())
	if objective_index < objectives.size():
		hud.set_compass_target(_marker_pos(objectives[objective_index]), true)
	else:
		hud.set_compass_target(Vector3.ZERO, false)


## The `objective` markers in order: by `order` when given, else as listed.
static func sorted_objectives(l: LevelLayout) -> Array:
	var list: Array = []
	var i := 0
	for m in l.markers_of("objective"):
		list.append([float((m as Dictionary).get("order", i)), i, m])
		i += 1
	list.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array = []
	for e in list:
		out.append(e[2])
	return out


## Reaching the current objective marker (within OBJECTIVE_REACH) moves on to the next one.
func _tick_objective() -> void:
	if objective_index >= objectives.size():
		return
	var p := _marker_pos(objectives[objective_index])
	var d := hero.global_position - p
	d.y = 0.0
	if d.length() <= OBJECTIVE_REACH:
		objective_index += 1
		_update_objective()


## Uses quick slot `slot` (QuickItems.use): the item comes off the save at once (persisted).
func use_quick(slot: int) -> bool:
	var s := _save()
	if s == null or hero == null or in_yard():
		return false
	var id := QuickItems.slot_item(s, hero.hero_id, slot)
	if not QuickItems.use(s, hero, slot, result):
		return false
	_toast("Used %s" % str(Consumables.def(id).get("name", id)))
	Game.persist()
	_refresh_quick()
	return true


func _refresh_quick() -> void:
	var s := _save()
	var list: Array = []
	if s != null and hero != null and not in_yard():
		for i in mini(2, Upgrades.quick_slots(s)):
			var id := QuickItems.slot_item(s, hero.hero_id, i)
			list.append({"id": id, "name": str(Consumables.def(id).get("name", id)) if id != "" else "",
					"count": Consumables.count(s, id) if id != "" else 0})
	var slots := list.size()
	if has_lantern():
		list.append({"id": QuickItems.LANTERN_ID, "name": "Spirit Lantern", "count": 1, "lantern": true,
				"ready": _lantern_cd <= 0.0})
	if hud != null:
		hud.set_quick(list)
	if touch != null:
		touch.quick_count = slots
		touch.lantern_slot = slots if has_lantern() else -1


# --- the Spirit Lantern ----------------------------------------------------------------------

## The Spirit Lantern is owned (save.upgrades): its quick entry shows and quick_3 uses it.
func has_lantern() -> bool:
	return QuickItems.owns_lantern(_save())


func lantern_cooldown() -> float:
	return _lantern_cd


## Reveals every hidden node within 6 m for 8 s, then cools down 12 s. False when not owned
## or still cooling.
func use_lantern() -> bool:
	if hero == null or not has_lantern() or _lantern_cd > 0.0 or _dying or cleared:
		return false
	QuickItems.lantern_reveal(get_tree(), hero.global_position, layout)
	_lantern_cd = QuickItems.LANTERN_COOLDOWN
	_toast("The Spirit Lantern glows")
	if _save() != null and _save().upgrades.has(EchoPulse.ITEM):
		EchoPulse.ring_out(world, hero.global_position)  # World 5's Echo Bell: spirits stand still
	_refresh_quick()
	return true


## A woken spirit nest gets the boss bar, and so does an elite while the hero is within
## ELITE_RANGE (the Aswang calls hud.show_boss itself).
func _tick_boss_bar() -> void:
	if hud == null or world == null or hero == null:
		return
	var shown := hud.boss_node()
	if shown is Enemy and (shown as Enemy).elite:
		if _flat_dist(shown as Node3D) > ELITE_RANGE:
			hud.hide_boss()
		return
	if shown != null:
		return
	for e in _elites:
		if is_instance_valid(e) and e.is_alive() and _flat_dist(e) <= ELITE_RANGE:
			hud.show_boss(str(Db.enemy(e.kind).get("name", e.kind)), e)
			return
	for obj in world.get_node("Objects").get_children():
		if obj is SpiritNest:
			var n := obj as SpiritNest
			if n.is_alive() and n.rules != null and n.rules.started:
				hud.show_boss(str(Db.enemy(n.kind).get("name", "Spirit nest")), n)
				return


func _flat_dist(n: Node3D) -> float:
	var d := n.global_position - hero.global_position
	d.y = 0.0
	return d.length()


# --- encounters ------------------------------------------------------------------------------

## Encounter gates rest open (the solver treats them as open too).
func _wire_encounters() -> void:
	encounters.clear()
	for item in layout.markers_of("encounter"):
		var m: Dictionary = item
		encounters.append({"marker": m, "cell": LevelBuilder._marker_cell(m), "state": "idle"})
		for g in _encounter_gates(m):
			g.hold_open(true)


func _encounter_gates(m: Dictionary) -> Array[Gate]:
	var out: Array[Gate] = []
	var ids: Variant = m.get("gates", [])
	if world == null or not ids is Array:
		return out
	for id in (ids as Array):
		var g := world.get_node("Objects").get_node_or_null(NodePath(str(id)))
		if g is Gate:
			out.append(g as Gate)
	return out


func _encounter_enemies(m: Dictionary) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var ids: Variant = m.get("enemies", [])
	if _enemies == null or not is_instance_valid(_enemies) or not ids is Array:
		return out
	for id in (ids as Array):
		var e := _enemies.get_node_or_null(NodePath(str(id)))
		if e is Enemy:
			out.append(e as Enemy)
	return out


## Stepping onto an encounter's cell wakes its enemies and shuts its gates behind the hero;
## the gates open again once every listed enemy is dead.
func _tick_encounters() -> void:
	if encounters.is_empty() or hero == null or layout == null:
		return
	var here := Vector2i(floori(hero.global_position.x / layout.cell), floori(hero.global_position.z / layout.cell))
	for enc in encounters:
		var m: Dictionary = enc.marker
		match str(enc.state):
			"idle":
				if here == (enc.cell as Vector2i):
					var alive := _living(_encounter_enemies(m))
					if alive.is_empty():
						enc.state = "done"
						continue
					enc.state = "active"
					for e in alive:
						e.alert()
					for g in _encounter_gates(m):
						g.hold_closed()
					_toast("Ambush!")
			"active":
				if _living(_encounter_enemies(m)).is_empty():
					enc.state = "done"
					for g in _encounter_gates(m):
						g.hold_open()


func _living(list: Array[Enemy]) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in list:
		if is_instance_valid(e) and e.is_alive():
			out.append(e)
	return out


## A death mid-fight respawns the hero outside: the gates open again and the encounter
## re-arms (its enemies keep their state).
func _reset_encounters() -> void:
	for enc in encounters:
		if str(enc.state) == "active":
			enc.state = "idle"
			for g in _encounter_gates(enc.marker):
				g.hold_open()


## Short label for the touch Use button: the target's prompt(), else "Use" ("Too heavy" for a
## block only Totoy can move: the full prompt doesn't fit the button).
func _interact_label() -> String:
	if not HUD3D.prompt_enabled_for(hero.interact_target, hero) and hero.interact_target is PushableBlock:
		return "Too heavy"
	return HUD3D.prompt_for(hero.interact_target, hero)


## The hero kit's Guard/Aim and Skill labels (HeroKit.button_labels()).
func button_labels() -> Dictionary:
	if hero != null and hero.kit != null and is_instance_valid(hero.kit) and hero.kit.has_method("button_labels"):
		return hero.kit.button_labels()
	return {"guard": "Guard", "skill": "Skill"}


func _handle_input_actions() -> void:
	if input.pressed.get("lock_on", false):
		lock_on.toggle()
	if input.pressed.get("lock_next", false):
		lock_on.next()
	if input.pressed.get("lock_release", false):
		lock_on.release()
	if input.pressed.get("quick_1", false):
		use_quick(0)
	if input.pressed.get("quick_2", false):
		use_quick(1)
	if input.pressed.get("quick_3", false):
		use_lantern()
	if input.pressed.get("pause", false) and _pause_cooldown <= 0.0:
		pause()


## Water is a fall-out, the same as void: one heart and back to safe ground.
func _on_water(body: Node3D) -> void:
	if body == hero and hero != null and hero.state != Hero.State.RIDE and not _dying and not cleared:
		_fall_out()


func _fall_out() -> void:
	var before := hero.vitals.quarters
	hero.vitals.lose(FALL_QUARTERS)
	hero.hurt_by = null
	hero.hurt_by_what = "wind" if hero.blown_t > 0.0 else "fall"
	if result != null:
		result.damage_taken_q += before - hero.vitals.quarters  # a fall breaks a no-damage trial
	hero.global_position = hero.last_safe + Vector3.UP * SPAWN_LIFT
	hero.last_ground_y = hero.last_safe.y
	hero.velocity = Vector3.ZERO
	follow_cam.snap()
	if hero.vitals.is_dead():
		_begin_death()


# --- checkpoints, death, respawn ---------------------------------------------------------------

func _on_checkpoint(body: Node3D, cp: Checkpoint) -> void:
	if body != hero:
		return
	respawn = Transform3D(Basis(Vector3.UP, respawn.basis.get_euler().y), cp.global_position)
	if cp.activate() and (night == null or not night.run.long):
		hero.vitals.heal(CHECKPOINT_HEAL)  # the first touch only (respawn heals to full)
	if hero.vitals.focus != null:
		hero.vitals.focus.refill()  # Teks's focus refills at every checkpoint touch
	last_checkpoint_id = cp.marker_id
	_write_resume()


func _begin_death() -> void:
	if _dying or cleared:
		return
	_dying = true
	Audio.sfx("death")
	Audio.fight("")
	if result != null:
		result.deaths += 1
	_death_t = 0.0
	_death_fading_in = false
	_tip.text = FallTips.tip(hero.hurt_by, hero.hero_id, hero.hurt_by_what)
	if result != null and result.deaths == FallTips.STORY_AFTER and str(SaveGame.setting("difficulty", "normal")) != "story":
		_tip.text += "\n\n" + str(FallTips.table().story)
	_tip.modulate.a = 0.0
	hero.input = null  # no control during the fade; restored on respawn
	touch.release_all()


func _tick_death(delta: float) -> void:
	_death_t += delta
	var f := clampf(_death_t / FADE_TIME, 0.0, 1.0)
	if not _death_fading_in:
		_fade.color.a = f
		_tip.modulate.a = f
		var stay := TIP_TIME if _tip.text != "" else 0.0
		if _death_t > FADE_TIME and input.pressed.values().has(true):
			stay = 0.0
		if _death_t >= FADE_TIME + stay and night != null:
			night.hero_down()
		elif _death_t >= FADE_TIME + stay:
			_respawn_hero()
			_death_fading_in = true
			_death_t = 0.0
	else:
		_fade.color.a = 1.0 - f
		_tip.modulate.a = 1.0 - minf(1.0, f * 2.5)
		if _death_t >= FADE_TIME:
			_fade.color.a = 0.0
			_dying = false


## Back on its feet at the respawn point with full hearts. Enemies keep their state.
func _respawn_hero() -> void:
	bank_spills()  # loot left lying when the hero fell is kept
	hero.input = input
	hero.revive(respawn.origin + Vector3.UP * SPAWN_LIFT)
	_reset_encounters()
	if yard != null:
		yard.hero_back()
	for obj in world.get_node("Objects").get_children():
		if obj is PushableBlock:
			(obj as PushableBlock).reset()
		elif obj is Torch:
			(obj as Torch).reset()
	follow_cam.snap()
	var yaw := respawn.basis.get_euler().y
	hero.facing = yaw
	hero.rotation.y = yaw
	follow_cam.yaw = yaw
	lock_on.release()


# --- exit ------------------------------------------------------------------------------------

func _on_exit(body: Node3D) -> void:
	if body != hero or cleared:
		return
	if in_yard():
		cleared = true
		Game.go_lobby()
		return
	cleared = true
	bank_spills()
	if result != null:
		result.outcome = "clear"
		result.time = elapsed
	for obj in world.get_node("Objects").get_children():
		if obj is LevelExit:
			(obj as LevelExit).finish()
	hero.input = null
	touch.release_all()
	touch.visible = false
	touch.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_bank_clear()
	_show_clear_panel()


## The clear is applied to the save as soon as the exit is reached (Game.apply_result also
## clears save.resume and persists), so a killed app keeps the clear and never offers to
## resume a cleared level. Continue / Replay then only leave.
func _bank_clear() -> void:
	if result == null:
		return
	var r := result
	result = null
	_clear_summary = Game.apply_result(r)


func _show_clear_panel() -> void:
	var panel := ClearPanel.new()
	panel.setup(layout, _clear_summary, _save())
	panel.continue_pressed.connect(_continue)
	panel.replay_pressed.connect(_replay)
	_clear_panel = panel
	_own(panel)


## Clear panel "Continue": the result goes to the save, then back to the lobby.
func _continue() -> void:
	if _left:
		return  # a double press
	_left = true
	if result != null:
		_bank_clear()
	Game.leave_to_lobby(_clear_summary)


static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d.%d" % [floori(whole / 60.0), whole % 60, int((seconds - float(whole)) * 10.0)]


## A night is over: nothing moves the hero any more, and what was found is kept.
func end_night() -> void:
	cleared = true
	bank_spills()
	hero.invulnerable = true
	hero.input = null
	touch.release_all()
	touch.visible = false
	touch.process_mode = Node.PROCESS_MODE_DISABLED
	_bank_run("quit")


## Pause "Restart level": what was found so far is kept (applied as a quit), then a fresh run.
func _restart_level() -> void:
	_bank_run("quit")
	Game.start_level(layout.id)


## Clear panel "Replay": the clear counts, then the level starts again.
func _replay() -> void:
	_bank_run("clear")
	Game.start_level(layout.id)


## Applies this run's result once (Game.apply_result) so no find is lost on a restart.
func _bank_run(outcome: String) -> void:
	var r := take_result(outcome)
	if r != null:
		Game.apply_result(r)


# --- pause -----------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if not _loaded:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _pause_menu != null:
		_pause_menu.back()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_write_resume()  # the app may be killed in the background: keep the run
		# Focus can drop while the level is still being built: pause once setup is done.
		pause.call_deferred()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_write_resume()  # the window is closing mid-level: offer the run next launch
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		pause()


func pause() -> void:
	if not _loaded or cleared or get_tree().paused:
		return
	get_tree().paused = true
	touch.release_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause_menu = PauseMenu.new()
	_pause_menu.one_try = night != null
	_pause_menu.practising = yard != null
	_pause_menu.foes_pressed.connect(_call_foes)
	if hero != null:
		_pause_menu.hero_id = hero.hero_id
		_pause_menu.labels = hero.kit.button_labels() if hero.kit else {}
		_pause_menu.device = hud.device() if hud != null else "kbd"
	_pause_menu.resume_pressed.connect(resume)
	_pause_menu.checkpoint_pressed.connect(_restart_from_checkpoint)
	_pause_menu.restart_pressed.connect(_restart_level)
	_pause_menu.quit_pressed.connect(_quit_to_lobby)
	if is_node_ready():
		add_child(_pause_menu)
	else:
		add_child.call_deferred(_pause_menu)


func resume() -> void:
	_close_pause()
	_pause_cooldown = PAUSE_COOLDOWN
	_capture_mouse()


func _close_pause() -> void:
	get_tree().paused = false
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null


## The practice yard's pause menu: "Call an enemy".
func _call_foes() -> void:
	_close_pause()
	if yard != null:
		yard.open_foes()


## Pause "Quit to lobby": keeps every find, but the level isn't cleared.
func _quit_to_lobby() -> void:
	_close_pause()
	if in_yard():
		Game.go_lobby()
		return
	var r := take_result("quit")
	if r == null:
		return  # already applied (a double press)
	Game.finish_level(r)


func _restart_from_checkpoint() -> void:
	_close_pause()
	_pause_cooldown = PAUSE_COOLDOWN
	_respawn_hero()
	_capture_mouse()


# --- mouse look (desktop) -----------------------------------------------------------------------

func _capture_mouse() -> void:
	if OS.has_feature("mobile") or (touch != null and touch.touch_active) or cleared:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not _loaded or get_tree().paused or cleared or (touch != null and touch.touch_active):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT \
				and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_capture_mouse()
			_swallow_click = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input.add_mouse((event as InputEventMouseMotion).screen_relative)
