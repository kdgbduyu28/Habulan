extends Node3D
## Performance check: one dungeon room, a hero, 20 enemies that keep respawning, and an
## FPS / draw-call overlay. `--props` adds 40 overworld props in view instead of the room.
## Open it with --spike, or by tapping the title screen's version line 5 times.

const ENEMY_COUNT := 20
const MIX := ["duwende", "aswang", "tiyanak", "duwende", "aswang"]

var hero: Hero
var hud: Hud
var _label: Label
var _samples: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var props := "--props" in OS.get_cmdline_user_args()
	Lighting.add_to(self, "dungeon" if not props else "overworld")
	if props:
		var world := OverworldBuilder.new()
		world.build_props_only(self, 40)
	else:
		RoomBuilder.build({"size": [6, 6], "waves": [], "decor": ["pillar", "barrel_large", "candle_triple"]},
			Vector3.ZERO, self, Db.dungeon("punso_ng_duwende"))
	hero = Hero.new()
	hero.setup(Game.save.active_hero)
	add_child(hero)
	hero.invuln = 1.0e9 # the spike measures rendering, not survival
	var cam := IsoCamera.new()
	cam.target = hero
	add_child(cam)
	hud = Hud.new()
	add_child(hud)
	hud.bind(hero)
	hud.show_bag(false)
	_label = UiKit.label("", 22, Color("#9effa0"))
	_label.position = Vector2(16, 190)
	hud.add_child(_label)
	for i in ENEMY_COUNT:
		_spawn()


func _spawn() -> void:
	var a := _rng.randf() * TAU
	var at := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(6.0, 10.0)
	var e := Enemy.spawn(self, MIX[_rng.randi() % MIX.size()], at, 1, false, {}, "ambient", true)
	e.died.connect(func(_x): get_tree().create_timer(1.0).timeout.connect(_spawn))


func _process(delta: float) -> void:
	_samples.append(delta)
	if _samples.size() > 120:
		_samples.pop_front()
	var avg := 0.0
	for s in _samples:
		avg += s
	avg /= _samples.size()
	_label.text = "FPS %d (avg %.0f)  draws %d  prims %dk  enemies %d  %s" % [
		Engine.get_frames_per_second(), 1.0 / maxf(avg, 0.0001),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		get_tree().get_nodes_in_group("enemy").size(), Display.profile()]
