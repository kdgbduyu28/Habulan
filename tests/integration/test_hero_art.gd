extends GutTest
## Art pass Task 2: heroes wear their KayKit looks, signature props (HeroProps) and animation
## states (HeroAnim and the kits), on the dev room with its imps removed.

var level: Level


func _load(hero_id: String) -> void:
	if level != null and is_instance_valid(level):
		for region in level.find_children("*", "NavigationRegion3D", true, false):
			(region as NavigationRegion3D).enabled = false
		level.queue_free()
		await wait_physics_frames(1)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("dev-room", hero_id)
	for e in get_tree().get_nodes_in_group("lockable"):
		if level.is_ancestor_of(e):
			e.queue_free()
	await wait_physics_frames(2)


func after_each() -> void:
	for a in ["attack_light", "move_forward"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	get_tree().paused = false


func _send(action: String, on: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func _under(prop: Variant, parent: Node) -> bool:
	return prop is Node and parent != null and parent.is_ancestor_of(prop as Node)


func test_each_hero_has_model_and_props() -> void:
	await _load("totoy")
	var fig := level.hero.figure
	assert_true(fig.is_model(), "Totoy wears his model")
	assert_eq(fig.look_id, "totoy")
	assert_true(_under(level.hero.props.get("lid"), fig.slot("hand_l")), "the lid is in the left hand")
	assert_true(_under(level.hero.props.get("stick"), fig.slot("hand_r")), "the stick is in the right hand")
	await _load("nene")
	fig = level.hero.figure
	assert_true(fig.is_model())
	assert_true(_under(level.hero.props.get("slingshot"), fig.slot("hand_r")), "the slingshot is in the right hand")
	assert_true(_under(level.hero.props.get("pouch"), fig), "the pouch is on the figure")
	await _load("teks")
	fig = level.hero.figure
	assert_true(fig.is_model())
	assert_true(_under(level.hero.props.get("cap"), fig.slot("head")), "the cap is on the head")
	assert_true(_under(level.hero.props.get("cards"), fig.slot("hand_r")), "the cards are in the right hand")


func test_set_hero_twice_no_leftover_props() -> void:
	await _load("totoy")
	var hero := level.hero
	hero.set_hero("totoy")
	hero.set_hero("teks")
	hero.set_hero("totoy")
	await wait_physics_frames(1)
	var figures := 0
	for c in hero.get_children():
		if c is Figure:
			figures += 1
	assert_eq(figures, 1, "one figure")
	assert_eq(hero.find_children("Lid", "", true, false).size(), 1, "one lid")
	assert_eq(hero.find_children("Cap", "", true, false).size(), 0, "Teks's cap went with his figure")
	assert_eq(hero.find_children("*", "AnimationPlayer", true, false).size(), 1, "one animation player")
	assert_eq(hero.figure.look_id, "totoy")
	assert_true(hero.kit is TotoyKit)


func test_locomotion_states() -> void:
	var h := Hero.new()
	autofree(h)
	h.state = Hero.State.IDLE
	h.velocity = Vector3.ZERO
	assert_eq(HeroAnim.state_for(h), "idle")
	h.state = Hero.State.MOVE
	h.velocity = Vector3(2.0, 0.0, 0.0)
	assert_eq(HeroAnim.state_for(h), "walk")
	h.velocity = Vector3(0.0, 0.0, 5.0)
	assert_eq(HeroAnim.state_for(h), "run")
	h.state = Hero.State.AIR
	h.velocity = Vector3(0.0, 3.0, 0.0)
	assert_eq(HeroAnim.state_for(h), "jump")
	h.velocity = Vector3(0.0, -2.0, 0.0)
	assert_eq(HeroAnim.state_for(h), "fall")
	h.state = Hero.State.LADDER
	assert_eq(HeroAnim.state_for(h), "climb")
	h.state = Hero.State.PUSH
	assert_eq(HeroAnim.state_for(h), "push")


func test_attacks_play_clips() -> void:
	for id in Db.HERO_IDS:
		await _load(id)
		_send("attack_light", true)
		await wait_physics_frames(2)
		assert_eq(level.hero.figure.state(), "attack_light", "%s's light attack plays its clip" % id)
		_send("attack_light", false)
		await wait_physics_frames(1)


func test_kit_props_still_work() -> void:
	await _load("totoy")
	var kit := level.hero.kit as TotoyKit
	var lid := level.hero.props.get("lid") as Node3D
	assert_not_null(lid)
	assert_true(lid.visible)
	kit.skill()
	assert_true(kit.lid_out(), "the lid flies")
	assert_false(lid.visible, "the held lid hides while it flies")
	assert_eq(level.hero.figure.state(), "throw")
	var waited := 0
	while kit.lid_out() and waited < 180:
		await wait_physics_frames(1)
		waited += 1
	assert_false(kit.lid_out(), "the lid came back")
	assert_true(lid.visible, "and shows in the hand again")
