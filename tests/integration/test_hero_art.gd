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


const ATTACKS := {
	"totoy": ["atk_slice", "atk_diag", "atk_chop", "atk_stab", "atk_punch"], "nene": ["shoot", "shoot_b"],
	"teks": ["flick", "atk_slice", "atk_diag", "toss"],
}


func test_attacks_play_clips() -> void:
	for id in Db.HERO_IDS:
		await _load(id)
		# Input timing varies with test order (the press may land a frame later), so watch a few
		# frames for the clip instead of sampling one exact frame.
		var seen := false
		_send("attack_light", true)
		for i in 8:
			await wait_physics_frames(1)
			if level.hero.figure.state() in ATTACKS[id]:
				seen = true
				break
		_send("attack_light", false)
		assert_true(seen, "%s's light attack plays its clip" % id)
		await wait_physics_frames(1)


func test_nene_heavy_is_a_kick_and_ends_facing_forward() -> void:
	await _load("nene")
	var fig := level.hero.figure
	level.hero.kit.heavy()
	assert_eq(fig.state(), "kick")
	assert_string_contains(fig.clip_for("kick"), "Unarmed_Melee_Attack_Kick")
	await wait_seconds(0.25)
	assert_gt(absf(fig.rotation.y), 0.5, "she whirls round")
	await wait_seconds(0.5)
	assert_almost_eq(fig.rotation.y, 0.0, 0.001, "and ends facing forward")
	level.hero.kit.heavy()
	await wait_seconds(0.15)
	level.hero._enter(Hero.State.DODGE)
	await wait_physics_frames(3)
	assert_almost_eq(fig.rotation.y, 0.0, 0.001, "a dodge cuts the whirl short")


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


## The look's palette map recolours a copy of the model's palette texture; the source keeps its
## colours. Nene's hair tile (column 1, row 0) turns black.
func test_palette_recolours_texture() -> void:
	var f := Figure.new()
	add_child_autofree(f)
	f.setup_model("nene", 1.1)
	var head := f.find_children("Rogue_Head", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var src_mat := head.mesh.surface_get_material(0) as BaseMaterial3D
	var src: Texture2D = src_mat.albedo_texture
	var used := (head.get_active_material(0) as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	assert_not_null(used)
	assert_ne(used, src, "a recoloured copy, not the shared source")
	var si := src.get_image()
	var ui := used.get_image()
	assert_not_null(si, "the source image is readable")
	assert_not_null(ui, "the recoloured image is readable")
	if si == null or ui == null:
		return
	if si.is_compressed():
		si.decompress()
	var px := Vector2i(int(si.get_width() * 1.5 / Figure.PALETTE_COLS), int(si.get_height() * 0.5 / Figure.PALETTE_ROWS))
	var before := si.get_pixelv(px)
	var after := ui.get_pixelv(px)
	assert_true(before.get_luminance() > 0.25, "the source hair is brown: %s" % before)
	assert_true(after.get_luminance() < 0.15, "Nene's hair is black: %s" % after)
	assert_same(Figure.recoloured(src, "nene", Db.look("nene")), used, "cached per texture and look")
	var skin := Vector2i(int(si.get_width() * 0.5 / Figure.PALETTE_COLS), px.y)
	assert_eq(ui.get_pixelv(skin), si.get_pixelv(skin), "an unmapped tile keeps its colour")


func test_totoy_hair_and_nene_ponytail() -> void:
	await _load("totoy")
	var fig := level.hero.figure
	var head := fig.slot("head")
	assert_true(_under(level.hero.props.get("hair"), head), "Totoy's spiky hair is on his head")
	assert_true(_under(level.hero.props.get("headband"), head), "and his red headband")
	assert_eq(head.find_children("Hair", "", false, false).size(), 1)
	assert_eq(head.find_children("Headband", "", false, false).size(), 1)
	await _load("nene")
	fig = level.hero.figure
	assert_true(_under(level.hero.props.get("ponytail"), fig.slot("head")), "Nene's ponytail hangs from her head")
