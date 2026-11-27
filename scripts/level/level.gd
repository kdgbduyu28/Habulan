class_name Level
extends Node3D
## Level scene root: builds a layout, spawns hero / camera / lock-on / HUD / touch / enemies and
## runs checkpoints, death and respawn, fall-out, exit and pause. Launching scenes/level.tscn
## directly loads Game.level_id with Game.selected_hero.

const FADE_TIME := 0.6
const FALL_QUARTERS := 4
const PAUSE_COOLDOWN := 0.25
const SPAWN_LIFT := 0.05

var layout: LevelLayout = null
var world: Node3D = null
var hero: Hero = null
var follow_cam: FollowCamera = null
var lock_on: LockOn = null
var hud: HUD3D = null
var touch: TouchControls3D = null
var input := HeroInput.new()
var respawn := Transform3D.IDENTITY
var elapsed := 0.0
var cleared := false
## Marker ids of the hero-only extras collected this run.
var found_extras: PackedStringArray = PackedStringArray()

var _loaded := false
var _enemies: Node3D = null
var _built: Array[Node] = []
var _dying := false
var _death_t := 0.0
var _death_fading_in := false
var _fade: ColorRect = null
var _pause_menu: PauseMenu = null
var _clear_panel: CanvasLayer = null
var _pause_cooldown := 0.0
var _swallow_click := false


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
	var g := get_node_or_null("/root/Game")
	if g != null:
		id = str(g.get("level_id"))
		hero_id = str(g.get("selected_hero"))
	load_level(id, hero_id)


func load_level(id: String, hero_id: String) -> void:
	_clear()
	layout = LevelLayout.parse(Db.level(id))
	for e in LayoutValidator.validate(layout):
		push_error("Level '%s': %s" % [id, e])
	world = LevelBuilder.build(layout)
	_own(world)
	LevelBuilder.bake_nav(world)
	_add_lighting()
	_spawn_hero(hero_id)
	_spawn_enemies()
	_wire_objects()
	_wire_puzzles()
	_add_ui()
	_loaded = true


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
			n.queue_free()
	_built.clear()
	_dying = false
	cleared = false
	elapsed = 0.0
	found_extras = PackedStringArray()
	hero = null


# --- building ----------------------------------------------------------------------------

func _add_lighting() -> void:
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


func _spawn_enemies() -> void:
	_enemies = Node3D.new()
	_enemies.name = "Enemies"
	_own(_enemies)
	for item in layout.markers_of("enemy"):
		var m: Dictionary = item
		var e := spawn_enemy(str(m.get("kind", "forest_imp")), _marker_pos(m) + Vector3.UP * SPAWN_LIFT)
		e.name = str(m.get("id", "enemy"))


## Spawns one enemy of `kind` at world `pos`, picking its class by the definition's `brain`
## (melee Enemy, flier Bat, ranged Wisp). An unknown kind warns and becomes a forest imp.
func spawn_enemy(kind: String, pos: Vector3) -> Enemy:
	var k := kind
	if Db.enemy(k).is_empty():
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
	return e


func _new_enemy(brain: String) -> Enemy:
	match brain:
		"flier":
			return Bat.new()
		"ranged":
			return Wisp.new()
		_:
			return Enemy.new()


func _wire_objects() -> void:
	for obj in world.get_node("Objects").get_children():
		if obj is Checkpoint:
			(obj as Checkpoint).reached.connect(_on_checkpoint.bind(obj))
		elif obj is LevelExit:
			(obj as LevelExit).reached.connect(_on_exit)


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
		if dst is Gate and src is Node and (src as Node).has_method("is_active"):
			(dst as Gate).add_source(src as Node)


## Records a collected hero-only extra and shows a toast.
func collect_extra(marker_id: String) -> void:
	if found_extras.has(marker_id):
		return
	found_extras.append(marker_id)
	if hud != null:
		var who := str(Db.hero_def(hero.hero_id).get("name", hero.hero_id)) if hero != null else ""
		hud.toast("Found: %s extra" % who)


func _add_ui() -> void:
	hud = HUD3D.new()
	_own(hud)
	hud.setup(hero, lock_on, follow_cam.camera)
	hud.set_objective("Find the exit")
	var labels := button_labels()
	touch = TouchControls3D.new(str(labels.get("guard", "Guard")), str(labels.get("skill", "Skill")))
	_own(touch)
	touch.touch_mode_changed.connect(func(active: bool) -> void: lock_on.touch_active = active)
	var layer := CanvasLayer.new()
	layer.name = "FadeLayer"
	layer.layer = 30
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_own(layer)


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


## Short label for the touch Use button: the target's prompt(), else "Push" or "Use".
func _interact_label() -> String:
	return HUD3D.prompt_for(hero.interact_target)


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
	if input.pressed.get("pause", false) and _pause_cooldown <= 0.0:
		pause()


func _fall_out() -> void:
	hero.vitals.lose(FALL_QUARTERS)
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
	cp.activate()
	if hero.vitals.focus != null:
		hero.vitals.focus.refill()  # Teks's focus refills at checkpoints (hearts don't)


func _begin_death() -> void:
	if _dying or cleared:
		return
	_dying = true
	_death_t = 0.0
	_death_fading_in = false
	hero.input = null  # no control during the fade; restored on respawn
	touch.release_all()


func _tick_death(delta: float) -> void:
	_death_t += delta
	var f := clampf(_death_t / FADE_TIME, 0.0, 1.0)
	if not _death_fading_in:
		_fade.color.a = f
		if _death_t >= FADE_TIME:
			_respawn_hero()
			_death_fading_in = true
			_death_t = 0.0
	else:
		_fade.color.a = 1.0 - f
		if _death_t >= FADE_TIME:
			_fade.color.a = 0.0
			_dying = false


## Back on its feet at the respawn point with full hearts. Enemies keep their state.
func _respawn_hero() -> void:
	hero.input = input
	hero.revive(respawn.origin + Vector3.UP * SPAWN_LIFT)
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
	cleared = true
	for obj in world.get_node("Objects").get_children():
		if obj is LevelExit:
			(obj as LevelExit).finish()
	hero.input = null
	touch.release_all()
	touch.visible = false
	touch.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_clear_panel()


func _show_clear_panel() -> void:
	_clear_panel = CanvasLayer.new()
	_clear_panel.name = "ClearPanel"
	_clear_panel.layer = 40
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clear_panel.add_child(root)
	root.add_child(UiKit.dimmer(0.6))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 28)
	center.add_child(panel)
	var v := UiKit.vbox(14)
	v.custom_minimum_size = Vector2(340, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("Level clear", 44, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label(layout.name, 28, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label("Time  %s" % format_time(elapsed), 26, UiKit.MUTED,
			HORIZONTAL_ALIGNMENT_CENTER))
	var replay := UiKit.button("Replay", UiKit.ACCENT, 28)
	replay.focus_mode = Control.FOCUS_ALL
	replay.pressed.connect(_restart_level)
	v.add_child(replay)
	_own(_clear_panel)
	replay.grab_focus.call_deferred()


static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d.%d" % [floori(whole / 60.0), whole % 60, int((seconds - float(whole)) * 10.0)]


func _restart_level() -> void:
	Game.start_level(layout.id)


func _back_to_picker() -> void:
	Game.go_picker()


# --- pause -----------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if not _loaded:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _pause_menu != null:
		resume()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		pause()


func pause() -> void:
	if not _loaded or cleared or get_tree().paused:
		return
	get_tree().paused = true
	touch.release_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause_menu = PauseMenu.new()
	_pause_menu.resume_pressed.connect(resume)
	_pause_menu.checkpoint_pressed.connect(_restart_from_checkpoint)
	_pause_menu.restart_pressed.connect(_restart_level)
	_pause_menu.picker_pressed.connect(_back_to_picker)
	add_child(_pause_menu)


func resume() -> void:
	_close_pause()
	_pause_cooldown = PAUSE_COOLDOWN
	_capture_mouse()


func _close_pause() -> void:
	get_tree().paused = false
	if _pause_menu != null and is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null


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
		input.add_mouse((event as InputEventMouseMotion).relative)
