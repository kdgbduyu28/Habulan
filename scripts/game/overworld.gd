extends Node3D
## The open field: walk around, talk to the barrio, inspect dungeons, switch heroes.

const AMBIENT_COUNT := 4

var hero: Hero
var hud: Hud
var camera: IsoCamera
var dialogue: DialogueBox
var pause_menu: PauseMenu
var entrances: Array = []
var npcs: Array = []
var _modal: Node
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	Lighting.add_to(self, "overworld")
	OverworldBuilder.new().build(self)
	for id in Db.dungeon_ids():
		entrances.append(DungeonEntrance.spawn(self, id))
	for id in Db.npcs():
		npcs.append(Npc.spawn(self, id))
	_spawn_ambient()

	camera = IsoCamera.new()
	add_child(camera)
	hud = Hud.new()
	add_child(hud)
	hud.show_bag(true)
	hud.pause_pressed.connect(func(): pause_menu.open(false))
	hud.bag_pressed.connect(_open_stash)
	dialogue = DialogueBox.new()
	add_child(dialogue)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.title_pressed.connect(Game.go_title)
	_spawn_hero(Game.save.active_hero, _spawn_point())
	Audio.music("overworld")

	await get_tree().process_frame
	if not Game.last_result.is_empty():
		var rs := ResultScreen.new()
		add_child(rs)
		rs.show_result(Game.last_result)
		Game.last_result = {}
		await rs.continued
	await dialogue.play_trigger(hero.hero_state(), "arrive_barrio")


func _spawn_point() -> Vector3:
	for e in entrances:
		if e.dungeon_id == Game.save.last_entrance:
			return e.interact_point() + Vector3(0, 0, 1.5)
	return OverworldBuilder.BARRIO + Vector3(0, 0, -2)


func _spawn_hero(class_id: String, at: Vector3) -> void:
	if hero != null:
		hero.queue_free()
	hero = Hero.new()
	hero.setup(class_id)
	hero.position = at
	add_child(hero)
	hero.camera_yaw = camera.yaw()
	hero.died.connect(_on_hero_died)
	camera.target = hero
	camera.snap()
	hud.bind(hero)


func switch_hero(class_id: String) -> void:
	if class_id == hero.class_id:
		return
	Game.set_active_hero(class_id)
	var at := hero.global_position
	_spawn_hero(class_id, at)
	hud.toast("Now playing: %s" % hero.hero_state().display_name(), UiKit.ACCENT)
	await dialogue.play_trigger(hero.hero_state(), "arrive_barrio")


func _spawn_ambient() -> void:
	var loot := Db.dungeon("kweba_sa_sapa")
	for i in AMBIENT_COUNT:
		var at := Vector3(_rng.randf_range(-35, 35), 0, _rng.randf_range(-95, -55))
		var e := Enemy.spawn(self, "aswang", at, 3, false, loot, "ambient")
		e.set_meta("home", at)


func _physics_process(_delta: float) -> void:
	if hero == null or _modal != null:
		return
	var best_label := ""
	var best_cb := Callable()
	var best_d := INF
	for e in entrances:
		var d: float = hero.global_position.distance_to(e.interact_point())
		if d < DungeonEntrance.RANGE and d < best_d:
			best_d = d
			best_label = "Inspect"
			best_cb = _inspect.bind(e.dungeon_id)
	for n in npcs:
		var d2: float = hero.global_position.distance_to(n.global_position)
		if d2 < Npc.RANGE + 0.6 and d2 < best_d:
			best_d = d2
			best_label = "Talk to %s" % n.def.name
			best_cb = _talk.bind(n)
	if best_label != "":
		hud.set_context(best_label, best_cb)
	elif hud.has_context():
		hud.clear_context()


func _unhandled_input(event: InputEvent) -> void:
	if _modal != null or dialogue.visible or pause_menu.visible:
		return
	if event.is_action_pressed("interact"):
		hud.trigger_context()
	elif event.is_action_pressed("pause"):
		pause_menu.open(false)


func _set_modal(m: Node) -> void:
	_modal = m
	hud.set_gameplay_input(m == null)
	hud.clear_context()
	if hero != null:
		hero.input_enabled = m == null
		hero.move_input(Vector2.ZERO)


func _inspect(id: String) -> void:
	var card := InspectCard.new()
	add_child(card)
	card.open(id)
	_set_modal(card)
	card.closed.connect(func(): _set_modal(null))
	card.enter.connect(func(dungeon_id, class_id):
		Game.save.last_entrance = dungeon_id
		Game.begin_run(dungeon_id, class_id))


func _talk(n: Npc) -> void:
	_set_modal(dialogue)
	var hs := hero.hero_state()
	var scene := StoryRunner.scene_for(Db.story(hs.class_id), hs, "talk:" + n.npc_id)
	if scene.is_empty():
		scene = n.idle_scene()
	else:
		StoryRunner.mark_seen(hs, scene)
	if not scene.is_empty():
		dialogue.play(scene)
		await dialogue.finished
	_set_modal(null)
	match n.def.get("action", ""):
		"shop":
			_open_shop()
		"rest":
			_rest()


func _rest() -> void:
	Game.refill_potions()
	hero.heal(hero.stats.max_hp)
	Game.persist()
	hud.toast("Potions refilled · HP restored · Saved", UiKit.OK)
	var panel := HeroSwitchPanel.new()
	add_child(panel)
	panel.open(hero.class_id)
	_set_modal(panel)
	panel.chosen.connect(func(c):
		_set_modal(null)
		switch_hero(c))
	panel.closed.connect(func(): _set_modal(null))


func _open_shop() -> void:
	var s := ShopScreen.new()
	add_child(s)
	s.open()
	_set_modal(s)
	s.closed.connect(func():
		_set_modal(null)
		hud.refresh_hero())


func _open_stash() -> void:
	if _modal != null:
		return
	var s := StashScreen.new()
	add_child(s)
	s.open(hero.class_id)
	_set_modal(s)
	s.closed.connect(func():
		_set_modal(null)
		hero.refresh_stats()
		hud.refresh_hero())


func _on_hero_died() -> void:
	# Ambient aswang can still knock you out: wake up at the well, nothing lost.
	hud.toast("You wake up by Lolo Kanor's well...", UiKit.MUTED, 3.0)
	await get_tree().create_timer(1.6).timeout
	_spawn_hero(hero.class_id, OverworldBuilder.BARRIO + Vector3(-5, 0, 3))
