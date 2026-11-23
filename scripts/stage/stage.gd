class_name Stage
extends Node2D
## A running stage: geometry (StageBuilder), backdrop, forward camera, touch controls and
## the hero. Enemies, pickups, HUD, death/respawn flow and results come in Tasks 9-11.
##
## Hook points: spawn_root / pickup_root / fx_root (Node2D containers), `hud` (slot for the
## HUD node), signals checkpoint_reached and hero_died, Hero.kit, `camera` (lock_arena /
## unlock), `touch` (release_all on pause).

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
var hud: Node
var world_root: Node2D
var spawn_root: Node2D
var pickup_root: Node2D
var fx_root: Node2D
var _setup_done := false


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
	backdrop.setup(layout.length)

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


func _container(node_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	add_child(n)
	return n


func _physics_process(_delta: float) -> void:
	if hero == null:
		return
	hero.min_x = camera.min_x()
	hero.max_x = camera.max_x()
	if hero.global_position.y > StageLayout.KILL_PLANE_Y:
		hero.kill(false)   # fell into a gap; Task 11 owns the life loss and respawn


func _process(_delta: float) -> void:
	if backdrop != null and camera != null:
		backdrop.follow(camera.left)
