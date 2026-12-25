extends GutTest
## The combat feel pass: sprint, directional dodges, swing steps, camera reach and fight music.

const LEVEL: PackedScene = preload("res://scenes/level.tscn")

var level: Level
var hero: Hero


func before_each() -> void:
	level = LEVEL.instantiate() as Level
	level.load_level("dev-room", "totoy")
	add_child_autofree(level)
	await wait_physics_frames(4)
	hero = level.hero


func after_each() -> void:
	for a in ["move_forward", "dodge", "jump"]:
		Input.action_release(a)


func _flat() -> float:
	return Vector3(hero.velocity.x, 0, hero.velocity.z).length()


func test_holding_dodge_sprints_until_stamina_runs_out() -> void:
	Input.action_press("move_forward")
	Input.action_press("dodge")
	await wait_physics_frames(3)
	assert_eq(hero.state, Hero.State.DODGE)
	await wait_physics_frames(32)
	assert_true(hero.sprinting, "still held after the dodge")
	hero.vitals.stamina = 0.1
	await wait_physics_frames(2)
	assert_false(hero.sprinting, "winded")
	hero.vitals.stamina = 80.0
	await wait_physics_frames(5)
	assert_false(hero.sprinting, "it takes a new dodge, not just stamina")


func test_a_tapped_dodge_does_not_sprint() -> void:
	Input.action_press("move_forward")
	Input.action_press("dodge")
	await wait_physics_frames(3)
	Input.action_release("dodge")
	await wait_physics_frames(35)
	assert_false(hero.sprinting)


func test_a_sprinting_jump_goes_no_faster_than_a_run() -> void:
	hero.input.move = Vector2(0, -1)
	hero._sprint_armed = true
	Input.action_press("move_forward")
	Input.action_press("dodge")
	await wait_physics_frames(40)
	Input.action_press("jump")
	await wait_physics_frames(3)
	assert_lt(_flat(), hero._run + 0.05)


func test_dodge_covers_the_same_ground() -> void:
	var total := 0.0
	for i in 100:
		total += HeroMotion.dodge_curve((i + 0.5) / 100.0) / 100.0
	assert_almost_eq(total, 1.0, 0.001)
	assert_gt(HeroMotion.dodge_curve(0.0), HeroMotion.dodge_curve(1.0))


func test_dodge_clip_follows_the_direction() -> void:
	assert_eq(HeroAnim.dodge_for(Vector3.FORWARD, 0.0), "dodge")
	assert_eq(HeroAnim.dodge_for(Vector3.BACK, 0.0), "dodge_back")
	assert_eq(HeroAnim.dodge_for(Vector3.RIGHT, 0.0), "dodge_r")
	assert_eq(HeroAnim.dodge_for(Vector3.LEFT, 0.0), "dodge_l")
	assert_eq(HeroAnim.dodge_for(Vector3.LEFT, PI * 0.5), "dodge", "facing left")


func test_an_attack_during_a_dodge_comes_out_of_it() -> void:
	hero.begin_dodge(hero._facing_dir())
	hero._dodge_queue = "light"
	await wait_physics_frames(24)
	assert_eq((hero.kit as TotoyKit).last_move(), "riposte")


func test_a_dodge_cuts_a_swing_short() -> void:
	for id in ["totoy", "nene", "teks"]:
		hero.set_hero(id)
		await wait_physics_frames(3)
		hero.kit.heavy()
		await wait_physics_frames(3)
		assert_eq(hero.state, Hero.State.ACT, id + " is mid-swing")
		Input.action_press("dodge")
		await wait_physics_frames(3)
		Input.action_release("dodge")
		assert_eq(hero.state, Hero.State.DODGE, id + " rolls at once")
		assert_false(hero.kit.busy(), id + " lets go of the swing")
		await wait_physics_frames(40)


func test_a_dodge_pressed_a_moment_early_still_comes() -> void:
	hero._enter(Hero.State.HURT)
	hero._state_t = 0.06
	Input.action_press("dodge")
	await wait_physics_frames(2)
	Input.action_release("dodge")
	assert_eq(hero.state, Hero.State.HURT)
	await wait_physics_frames(6)
	assert_eq(hero.state, Hero.State.DODGE)


func test_swing_step_stops_at_an_edge() -> void:
	assert_true(hero._safe_ahead(hero._facing_dir()), "open floor")
	hero.global_position += Vector3.UP * 3.0
	assert_false(hero._safe_ahead(hero._facing_dir()), "nothing underfoot")


## A 6 x 6 m slab high over nothing, with the hero on it 1 m from the edge they roll at.
func _roll_off_slab(below: float) -> void:
	for part in [[Vector3(200, 40, 200), 6.0], [Vector3(206, 40 - below, 200), 6.0]]:
		if part[0].x > 200.0 and below <= 0.0:
			continue
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(part[1], 1, part[1])
		c.shape = s
		b.add_child(c)
		level.add_child(b)
		b.global_position = part[0] - Vector3(0, 0.5, 0)
	hero.global_position = Vector3(202, 40.05, 200)
	await wait_physics_frames(4)
	assert_true(hero.is_on_floor())
	hero.begin_dodge(Vector3.RIGHT)
	await wait_physics_frames(24)


func test_a_roll_stops_at_a_deadly_edge() -> void:
	await _roll_off_slab(0.0)
	assert_almost_eq(hero.global_position.y, 40.0, 0.2)
	assert_gt(hero.global_position.x, 202.2, "it goes as far as it can")
	assert_lt(hero.global_position.x, 203.2)


func test_a_roll_still_goes_down_to_lower_ground() -> void:
	await _roll_off_slab(2.0)
	assert_gt(hero.global_position.x, 203.4)


func test_death_and_respawn_settle_the_body() -> void:
	hero.kit.light()
	hero.figure.squash(0.3)
	hero.figure.lean(0.3, 0.3)
	hero.revive(hero.global_position)
	assert_almost_eq(hero.figure.body().rotation.length(), 0.0, 0.001)


func test_hero_swap_mid_swing() -> void:
	hero.kit.light()
	await wait_process_frames(3)
	hero.set_hero("nene")
	await wait_process_frames(5)
	assert_eq(hero.hero_id, "nene")
	assert_eq(hero.figure.look_id, "nene")


func test_camera_arm_goes_in_fast_and_out_slowly() -> void:
	assert_almost_eq(CameraRig.ease_arm(5.5, 2.0, 5.5, 0.016), 2.2, 0.001)
	var back := CameraRig.ease_arm(2.0, 2.0, 5.5, 0.016)
	assert_gt(back, 2.0)
	assert_lt(back, 2.4)


func test_stick_curve_is_gentle_near_the_centre() -> void:
	assert_lt(CameraRig.stick_curve(Vector2(0.3, 0)).x, 0.2)
	assert_almost_eq(CameraRig.stick_curve(Vector2(1, 0)).x, 1.0, 0.001)


func test_locked_view_can_be_pushed_aside() -> void:
	var foe := level.spawn_enemy("forest_imp", hero.global_position + Vector3(0, 0, -4))
	foe.set_physics_process(false)
	level.lock_on._set_target(foe)
	await wait_physics_frames(40)
	var was := level.follow_cam.yaw
	hero.input.add_mouse(Vector2(120, 0))
	await wait_physics_frames(12)
	assert_lt(level.follow_cam.yaw, was - 0.05, "the mouse still turns the view")
	await wait_physics_frames(120)
	assert_almost_eq(level.follow_cam.yaw, was, 0.06, "and it comes back to the foe")


func test_fight_music_follows_awake_foes() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
	assert_eq(level.fight_near(), "")
	var foe := level.spawn_enemy("forest_imp", hero.global_position + Vector3(0, 0, -5))
	foe.alert()
	await wait_physics_frames(3)
	assert_eq(level.fight_near(), "fight")


func test_a_heavy_held_on_touch_after_a_dodge_still_counts_as_out_of_it() -> void:
	assert_gt(Hero.DODGE_ATTACK_TIME, PressClassifier.HOLD + 0.1)
	var hero := level.hero
	Input.action_press("dodge")
	await wait_physics_frames(3)
	Input.action_release("dodge")
	while hero.state == Hero.State.DODGE:
		await wait_physics_frames(1)
	await wait_seconds(PressClassifier.HOLD)
	assert_eq(hero.kit.opening(), "dodge")
	await wait_seconds(0.3)
	assert_eq(hero.kit.opening(), "", "but not for ever")


func test_a_hero_slides_off_an_enemys_head() -> void:
	for kind: String in ["burrow_mite", "crystal_beetle", "forest_imp", "root_husk"]:
		var grid := ["#############"]
		for i in 9:
			grid.append("#...........#")
		grid.append("#############")
		var room := LEVEL.instantiate() as Level
		add_child_autofree(room)
		room.load_data({"id": "heads", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "seed": 1,
				"extras_required": false, "legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}}, "grid": grid, "links": [],
				"markers": [{"id": "s", "type": "start", "at": [2, 5]}, {"id": "e", "type": "exit", "at": [11, 1]},
				{"id": "m", "type": "enemy", "kind": kind, "at": [6, 5]}]}, "nene")
		await wait_physics_frames(6)
		var foe: Enemy = null
		for e: Node in get_tree().get_nodes_in_group("enemies"):
			if room.is_ancestor_of(e):
				foe = e as Enemy
		assert_not_null(foe, kind)
		foe.set_physics_process(false)  # it holds still
		room.hero.global_position = foe.global_position + Vector3.UP * 2.0
		await wait_seconds(1.2)
		assert_almost_eq(room.hero.global_position.y, foe.global_position.y, 0.15, "%s: back on the ground" % kind)
		room.queue_free()
		await wait_physics_frames(2)


func _room_with(kind: String) -> Array:
	var grid := ["#############"]
	for i in 9:
		grid.append("#...........#")
	grid.append("#############")
	var room := LEVEL.instantiate() as Level
	add_child_autofree(room)
	room.load_data({"id": "roll", "name": "t", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "seed": 1,
			"extras_required": false, "legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}}, "grid": grid, "links": [],
			"markers": [{"id": "s", "type": "start", "at": [2, 5]}, {"id": "e", "type": "exit", "at": [11, 1]},
			{"id": "m", "type": "enemy", "kind": kind, "at": [6, 5]}]}, "nene")
	await wait_physics_frames(6)
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if room.is_ancestor_of(e):
			e.set_physics_process(false)
			return [room, e]
	return [room, null]


func test_a_roll_slips_past_an_enemy_and_a_walk_does_not() -> void:
	for kind: String in ["forest_imp", "crystal_beetle", "horned_charger"]:
		var r: Array = await _room_with(kind)
		var h: Hero = r[0].hero
		var foe: Enemy = r[1]
		var reach := Hero.RADIUS + 0.25 * foe.size_mult
		h.global_position = foe.global_position + Vector3(-reach - 0.1, 0.05, 0)
		await wait_physics_frames(2)
		h.begin_dodge(Vector3.RIGHT)
		await wait_seconds(0.9)
		assert_gt(absf(h.global_position.x - foe.global_position.x), reach - 0.05, "%s: not left inside it" % kind)
		assert_true(h._passing.is_empty(), "%s: solid again" % kind)
		if kind != "horned_charger":
			assert_gt(h.global_position.x, foe.global_position.x, "%s: out the other side" % kind)
		r[0].queue_free()
		await wait_physics_frames(2)
