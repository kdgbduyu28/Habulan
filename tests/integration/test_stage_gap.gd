extends GutTest

func _layout() -> StageLayout:
	return StageLayout.from_dict({"id": "t", "world": 1, "name": "t", "difficulty": 1.0,
		"recommended_power": 1, "item_level": 1, "length": 3000, "end_x": 2900,
		"rewards": {"coins": 0, "xp": 0, "first_clear_crystals": 0},
		"ground": [[0, 600, 600], [900, 3000, 600]], "platforms": [], "checkpoints": [300],
		"villagers": [], "pickups": [], "secrets": [], "spawns": [], "arenas": [],
		"boss": "", "reward_room": false})

func test_gap_costs_one_life_and_respawns() -> void:
	var stage = load("res://scenes/stage.tscn").instantiate()
	var run := RunState.new("t", "nene")
	stage.auto_setup = false
	add_child_autofree(stage)
	stage.setup(_layout(), run)
	run.reach_checkpoint(300)
	stage.hero.global_position = Vector2(750, 400)  # over the gap
	await wait_physics_frames(150)
	assert_eq(run.lives, 2)
	assert_eq(run.deaths, 1)
	assert_lt(stage.hero.global_position.x, 600.0)
	assert_lt(stage.hero.global_position.y, 601.0)

func test_focus_out_pauses() -> void:
	var stage = load("res://scenes/stage.tscn").instantiate()
	stage.auto_setup = false
	add_child_autofree(stage)
	stage.setup(_layout(), RunState.new("t", "nene"))
	stage.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(get_tree().paused)
	get_tree().paused = false
