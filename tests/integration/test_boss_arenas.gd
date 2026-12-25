extends GutTest
## Every boss fights in the arena the player sees: its middle is the floor's middle, and there is no
## part of the floor where the last boss can't reach a hero who stands still.

const BOSSES := {"1-B": "aswang", "2-B": "duwende_king", "3-B": "tikbalang", "4-B": "kapre", "5-B": "white_lady", "6-B": "hari"}

var _real_save: SaveGame = null


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	for i in range(1, 7):
		Game.save.seen["pre_boss_%d" % i] = true


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _open(id: String) -> Level:
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(id, "nene")
	return level


func _boss(level: Level) -> Enemy:
	var best: Enemy = null
	for e in level._enemies.get_children():
		if e is Enemy and (best == null or (e as Enemy).max_hp > best.max_hp):
			best = e
	return best


func test_a_boss_measures_from_the_middle_of_its_arena() -> void:
	for id: String in BOSSES:
		var level := _open(id)
		var mid := level.layout.world_pos(12, 9)
		var home: Vector3 = _boss(level).get("home")
		assert_almost_eq(Vector2(home.x - mid.x, home.z - mid.z).length(), 0.0, 0.1, id)
		level.queue_free()
		await wait_physics_frames(2)


func test_hari_still_waits_by_his_throne() -> void:
	var level := _open("6-B")
	var h := _boss(level) as Hari
	var post := level.layout.world_pos(12, 6)
	assert_almost_eq(h.global_position.z, post.z, 0.2)
	h.global_position += Vector3(3, 0, 5)
	h._calm()
	assert_almost_eq(h.global_position.z, post.z, 0.2, "back there when the hero falls")


func test_haris_spikes_reach_the_whole_floor() -> void:
	var level := _open("6-B")
	var h := _boss(level) as Hari
	for at: Vector2i in [Vector2i(12, 15), Vector2i(12, 16), Vector2i(5, 9), Vector2i(19, 9), Vector2i(12, 2)]:
		var before := get_tree().get_nodes_in_group("dark_burst").size()
		level.hero.global_position = level.layout.world_pos(at.x, at.y) + Vector3.UP * 0.1
		h.target = level.hero
		h._spike()
		assert_eq(get_tree().get_nodes_in_group("dark_burst").size(), before + 1, str(at))


func test_the_kings_slam_knocks_his_soldiers_over() -> void:
	var level := _open("2-B")
	level.hero.invulnerable = true
	var k := _boss(level) as DuwendeKing
	await wait_physics_frames(3)
	k._call_soldiers()
	await wait_physics_frames(3)
	assert_gt(k.living_soldiers(), 0)
	k._slam()
	for s in k.soldiers:
		assert_eq((s as Enemy).state(), "stagger")


func test_hari_cannot_be_shot_from_the_corridor() -> void:
	var level := _open("6-B")
	level.hero.invulnerable = true
	var h := _boss(level) as Hari
	await wait_physics_frames(3)
	var blow := HitInfo.new()
	blow.team = "hero"
	blow.source = "shot"
	blow.damage = 20
	level.hero.global_position = h.home + Vector3(0, 0.1, h.arena_radius + 2.0)
	var full := h.hp
	h.take_hit(blow)
	assert_eq(h.hp, full)
	level.hero.global_position = h.home + Vector3(0, 0.1, h.arena_radius - 2.0)
	h.take_hit(blow)
	assert_lt(h.hp, full)
