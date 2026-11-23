class_name Stage
extends Node2D
## A running stage: geometry (StageBuilder), backdrop, forward camera, touch controls, hero,
## spawner, pickups, villagers, checkpoints and HUD. Death / respawn / game over / clear / pause
## live in StageFlow.
##
## Boss stages: `boss_fight` (BossFight) runs the encounter and calls `_on_boss_defeated()`.

signal checkpoint_reached(x: float)
signal hero_died

const HERO_START_X := 120.0

## Tests set this false and call setup(layout, run) themselves.
var auto_setup := true
var layout: StageLayout
var run: RunState
var hero: Hero
var camera: ForwardCamera
var backdrop: Backdrop
var touch: TouchControls
var hud: Hud
var spawner: Spawner
var flow: StageFlow
var boss_fight: BossFight
var world_root: Node2D
var spawn_root: Node2D
var pickup_root: Node2D
var fx_root: Node2D
var _setup_done := false
var _last_hp := INF


func _ready() -> void:
	if not auto_setup:
		return
	if Game.run == null:
		Game.make_run(_cmdline_stage_id())
	setup(StageLayout.from_dict(Db.stage(Game.run.stage_id)), Game.run)


static func _cmdline_stage_id() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			return arg.trim_prefix("--stage=")
	return "1-1"


func setup(p_layout: StageLayout, p_run: RunState) -> void:
	if _setup_done:
		return
	_setup_done = true
	layout = p_layout
	run = p_run

	backdrop = Backdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	backdrop.setup(layout.length, layout.backdrop_tint)

	world_root = StageBuilder.build(layout)
	add_child(world_root)
	spawn_root = _container("Spawns")
	pickup_root = _container("Pickups")

	hero = Hero.new()
	hero.name = "Hero"
	add_child(hero)
	hero.setup(run.hero_id, Game.stats(run.hero_id))
	hero.position = layout.respawn_point(HERO_START_X)
	hero.died.connect(func(): hero_died.emit())

	fx_root = _container("Fx")
	camera = ForwardCamera.new()
	camera.name = "Camera"
	camera.target = hero
	add_child(camera)
	HeroKit.attach(hero, fx_root, camera)
	touch = TouchControls.new()
	touch.name = "TouchControls"
	add_child(touch)

	Game.run = run
	spawner = Spawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.setup(layout, camera, hero, spawn_root)
	spawner.dropped.connect(_on_dropped)
	spawner.enemy_died.connect(func(_e): Audio.sfx("enemy_die"))
	_populate()

	hud = Hud.new()
	add_child(hud)
	hud.setup(run, hero)
	flow = StageFlow.new()
	flow.name = "Flow"
	add_child(flow)
	flow.setup(self)
	hud.pause_pressed.connect(flow.open_pause)
	spawner.arena_cleared.connect(func(_i): hud.show_go())
	hero_died.connect(flow.on_hero_died)
	boss_fight = BossFight.new()
	boss_fight.name = "BossFight"
	add_child(boss_fight)
	boss_fight.setup(self)
	hero_died.connect(boss_fight.on_hero_died)
	hero.hp_changed.connect(_on_hero_hp)
	Audio.music("stage")


func _container(node_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	add_child(n)
	return n


func _physics_process(delta: float) -> void:
	if hero == null or flow == null:
		return
	hero.min_x = camera.min_x()
	hero.max_x = minf(camera.max_x(), layout.length - 24.0)   # never off the end of the world
	if flow.is_running():
		run.elapsed += delta
	if not hero.dead and hero.global_position.y > StageLayout.KILL_PLANE_Y:
		hero.kill(false)   # fell into a gap: StageFlow counts the life and respawns
	elif flow.is_playing() and not hero.dead and layout.boss == "" \
			and hero.global_position.x >= layout.end_x:
		flow.clear_stage()


## BossFight calls this once the boss is down (and the reward chest opened, if the stage has
## a reward room): runs the clear flow.
func _on_boss_defeated() -> void:
	if flow != null:
		flow.clear_stage()


func _notification(what: int) -> void:
	if flow == null:
		return
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			flow.open_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if flow.is_pause_open():
				flow.resume()
			else:
				flow.open_pause()


func _unhandled_input(event: InputEvent) -> void:
	if flow != null and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		flow.open_pause()


# --- pickups, villagers, checkpoints ----------------------------------------------------------

func _populate() -> void:
	for p in layout.pickups:
		_spawn_pickup(str(p.get("type", "coin")), Vector2(float(p.get("x", 0)), float(p.get("y", 0))))
	for sec in layout.secrets:
		var id := str(sec.get("id", ""))
		if id == "" or Game.save.progress.secrets.has(id):
			continue
		_spawn_pickup("crystal", Vector2(float(sec.get("x", 0)), float(sec.get("y", 0))), id)
	for v in layout.villagers:
		var vil := Villager.new()
		vil.position = v
		pickup_root.add_child(vil)
		vil.rescued.connect(_on_villager)
	for cx in layout.checkpoints:
		var top := layout.ground_top(cx)
		var cp := Checkpoint.new()
		cp.position = Vector2(cx, top if top != INF else 600.0)
		cp.hero = hero
		pickup_root.add_child(cp)
		cp.reached.connect(_on_checkpoint)


## Pickups are spawned from physics callbacks (kills, rescues), where adding an Area2D is not
## allowed, so spawning is deferred. _populate (called from setup) spawns immediately.
func _make_pickup(kind: String, at: Vector2, secret := "", burst := Vector2.ZERO) -> void:
	_spawn_pickup.call_deferred(kind, at, secret, burst)


func _spawn_pickup(kind: String, at: Vector2, secret := "", burst := Vector2.ZERO) -> void:
	var pk := Pickup.spawn(pickup_root, kind, at, secret, burst)
	pk.collected.connect(_on_pickup)


## A burst of coins flying out of `at` (boss death, chest). The stage clears right after both,
## before the hero could collect anything, so the burst is credited straight to the run
## (RunState.add_coins, so extra lives still count) and the coins flying out are visual only.
func coin_burst(at: Vector2, n: int) -> void:
	var top := layout.ground_top(at.x)
	if top != INF:
		at.y = clampf(at.y, top - 150.0, top - 30.0)
	if run.add_coins(n) > 0:
		hud.pop("1UP")
		Audio.sfx("oneup")
	Audio.sfx("coin")
	for i in n:
		var k := float(i) - float(n - 1) * 0.5
		_spawn_fx_coin.call_deferred(at, Vector2(k * 36.0, Game.rng.randf_range(-40.0, 10.0)))


func _spawn_fx_coin(at: Vector2, burst: Vector2) -> void:
	Pickup.spawn(pickup_root, "coin", at, "", burst, false)


func _on_dropped(kind: String, at: Vector2) -> void:
	var top := layout.ground_top(at.x)
	if top != INF:
		at.y = clampf(at.y, top - 150.0, top - 30.0)   # keep drops within jumping reach
	_make_pickup(kind, at)


func _on_pickup(p: Pickup) -> void:
	var kit := hero.kit as HeroKit
	match p.kind:
		"coin":
			Audio.sfx("coin")
			if run.add_coins(1) > 0:
				hud.pop("1UP")
				Audio.sfx("oneup")
		"food":
			Audio.sfx("pickup")
			hero.heal(hero.max_hp * 0.3)
		"special":
			Audio.sfx("pickup")
			if kit != null:
				kit.refill_special(1)
		"crystal":
			Audio.sfx("pickup")
			if p.secret_id == "" or run.find_secret(p.secret_id):
				run.crystals += 1
		_:
			Audio.sfx("pickup")
			if kit != null and p.kind.begins_with("power_"):
				kit.apply_power(p.kind)


func _on_villager(v: Villager) -> void:
	run.free_villager()
	Audio.sfx("villager")
	for i in 5:
		_make_pickup("coin", v.global_position + Vector2(0, -50),
			"", Vector2(-80.0 + 40.0 * i, Game.rng.randf_range(-10.0, 20.0)))
	if Game.rng.randf() < 0.3:
		var kinds := ["power_rapid", "power_spread", "power_heavy"]
		_make_pickup(kinds[Game.rng.randi() % kinds.size()], v.global_position + Vector2(0, -90))


func _on_checkpoint(x: float) -> void:
	if run.reach_checkpoint(x):
		Audio.sfx("checkpoint")
		checkpoint_reached.emit(x)


func _on_hero_hp(hp: float, _max_hp: float) -> void:
	if hp < _last_hp and hp > 0.0:
		Audio.sfx("hurt")
	_last_hp = hp


func _process(_delta: float) -> void:
	if backdrop != null and camera != null:
		backdrop.follow(camera.left)
