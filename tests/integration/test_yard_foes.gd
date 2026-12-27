extends GutTest
## Every enemy that can be called to the practice yard. Its own file, so the parallel runner can
## split it from the rest.

var _real: SaveGame


func before_each() -> void:
	_real = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	Game.save = _real
	get_tree().paused = false


func _yard(hero := "nene") -> Level:
	Game.play_yard(hero)
	assert_eq(Game.level_id, PracticeYard.LEVEL)
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level(Game.level_id, hero)
	return level


func test_every_enemy_that_can_be_called_behaves() -> void:
	var level := _yard("nene")
	await wait_physics_frames(3)
	assert_eq(PracticeYard.known_foes(Game.save), PackedStringArray(["forest_imp"]))
	for kind in Db.enemies():
		Game.save.bestiary[str(kind)] = 1
	var kinds := PracticeYard.known_foes(Game.save)
	assert_gt(kinds.size(), 15)
	for kind in kinds:
		assert_false(LayoutValidator.is_boss(kind), kind)
		level.yard.call_foes(kind, 3)
		await wait_physics_frames(40)
		assert_eq(level.yard.foes.size(), 3, kind)
		assert_eq(level.yard.foes[0].kind, kind)
		assert_true(level.yard.someone_there(), kind)
	level.yard.send_away()
	await wait_physics_frames(2)
	assert_false(level.yard.someone_there())
	assert_eq(level.yard.dummies.size(), 2)
	assert_true(is_instance_valid(level.yard.dummies[0]))
