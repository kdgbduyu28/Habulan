extends GutTest
## What is made ready before a fight, so that nothing stops the game in the middle of one: shared
## creature shapes, the bodies of those still to be called in, and every sound file.


func before_each() -> void:
	assert_false(get_tree().paused, "the test before left the game running")


## A boss level opens with a talk, which pauses the game; the next test needs it running.
func after_each() -> void:
	get_tree().paused = false


func _look(kind: String) -> EnemyLook:
	var l := EnemyLook.for_kind(kind, Db.enemy(kind))
	add_child_autofree(l)
	l.build(Db.enemy(kind), Figure.BASE_HEIGHT)
	return l


func test_the_second_of_a_kind_makes_no_new_shapes() -> void:
	for kind in Db.enemies():
		_look(str(kind))
		var shapes := EnemyLook._shapes.size()
		var joined := Toon._joined.size()
		_look(str(kind))
		assert_eq(EnemyLook._shapes.size(), shapes, "%s: shapes" % kind)
		assert_eq(Toon._joined.size(), joined, "%s: joined meshes" % kind)


## Looks share their shapes, so one that bends a shape must not bend everybody's.
func test_no_look_bends_a_shared_shape() -> void:
	for kind in Db.enemies():
		_look(str(kind))
	for key: Array in EnemyLook._shapes:
		var m: Mesh = EnemyLook._shapes[key]
		match str(key[0]):
			"sphere", "eye":
				assert_almost_eq((m as SphereMesh).radius, float(key[1]), 0.0001, str(key))
			"capsule":
				assert_almost_eq((m as CapsuleMesh).radius, float(key[1]), 0.0001, str(key))
			"cone":
				assert_eq((m as CylinderMesh).top_radius, 0.0, str(key))
				assert_eq((m as CylinderMesh).radial_segments, 8, str(key))
			"cylinder":
				assert_almost_eq((m as CylinderMesh).top_radius, float(key[1]), 0.0001, str(key))
			"box":
				assert_eq((m as BoxMesh).size, key[1] as Vector3, str(key))


func test_a_level_knows_who_may_be_called_in() -> void:
	for id in ["2-B:tin_soldier", "6-B:shadow_guard"]:
		var level := Level.new()
		add_child_autofree(level)
		level.load_level(id.get_slice(":", 0), "totoy")
		assert_has(level.kinds_to_come(), id.get_slice(":", 1), id)
		var shapes := EnemyLook._shapes.size()
		_look(id.get_slice(":", 1))
		assert_eq(EnemyLook._shapes.size(), shapes, id + ": already made")


func test_every_caller_and_called_kind_exists() -> void:
	for k in Level.CALLS:
		assert_false(Db.enemy(k).is_empty(), k)
		for c in Level.CALLS[k]:
			assert_false(Db.enemy(c).is_empty(), c)


func test_every_sound_is_read_ahead_those_of_a_fight_first() -> void:
	var files: Array = Audio.to_read()
	for ev in Audio.SFX_MAP:
		for f in Audio.files_of(ev):
			assert_has(files, f)
	for f in files:
		assert_true(ResourceLoader.exists(f), f)
	assert_true(files.slice(0, 40).has(Audio.files_of("hit_heavy")[0]))
	var before: int = files.size()
	Audio._unread = files
	Audio._read_in = 0
	Audio._read_ahead()
	assert_eq(files.size(), before - 1, "one file at a time")
	Audio._read_ahead()
	assert_eq(files.size(), before - 1, "and not every frame")
	Audio._unread = null
