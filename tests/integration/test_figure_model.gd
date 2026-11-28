extends GutTest
## Art pass Task 1: the model-backed Figure (KayKit glTF + data/looks.json), its animation
## states and slots, and the textured toon shader.


func _figure(look := "totoy", height := 1.1) -> Figure:
	var f := Figure.new()
	add_child_autofree(f)
	f.setup_model(look, height)
	return f


## Feet-to-head-top height in Figure space, from the scale setup_model applied (headless runs
## have no real skinned AABBs).
func _height(f: Figure) -> float:
	return Figure.MODEL_HEIGHT * f.model_root().scale.y * f.body().scale.y


func _visible_meshes(f: Figure) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in f.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).is_visible_in_tree():
			out.append(n as MeshInstance3D)
	return out


func _mesh(f: Figure, mesh_name: String) -> MeshInstance3D:
	var found := f.find_children(mesh_name, "MeshInstance3D", true, false)
	return found[0] as MeshInstance3D if not found.is_empty() else null


func test_hero_looks_load() -> void:
	for id in ["totoy", "nene", "teks"]:
		var f := _figure(id)
		assert_true(f.is_model(), "%s is model-backed" % id)
		assert_eq(f.find_children("*", "Skeleton3D", true, false).size(), 1, "%s: one skeleton" % id)
		assert_eq(f.find_children("*", "AnimationPlayer", true, false).size(), 1, "%s: one player" % id)
		assert_eq(f.look_id, id)


func test_height_matches() -> void:
	var f := _figure("totoy", 1.1)
	assert_almost_eq(_height(f), 1.1, 0.1, "feet to head top is the height argument")
	var bottom := f.body().position.y + f.model_root().position.y
	assert_almost_eq(bottom, 0.0, 0.05, "the feet stand on the figure origin")
	assert_almost_eq(f.visual_height(), 1.1, 0.1)
	var tall := _figure("villager_a", 1.05)
	assert_almost_eq(_height(tall), 1.05, 0.1)


func test_hidden_parts() -> void:
	var f := _figure("totoy")
	var hat := _mesh(f, "Barbarian_Hat")
	var axe := _mesh(f, "2H_Axe")
	var cape := _mesh(f, "Barbarian_Cape")
	assert_not_null(hat)
	assert_not_null(axe)
	assert_not_null(cape)
	assert_false(hat.visible, "the hat is hidden")
	assert_false(axe.visible, "the axe is hidden")
	assert_true(cape.is_visible_in_tree(), "the cape shows")


func test_all_states_have_clips() -> void:
	var f := _figure("totoy")
	var p := f.anim_player()
	assert_not_null(p)
	var names := PackedStringArray()
	for full in p.get_animation_list():
		var s := str(full)
		names.append(s.get_slice("/", s.get_slice_count("/") - 1))
	for st: String in Figure.STATES:
		var clip := str(Figure.STATES[st])
		assert_true(names.has(clip), "%s -> %s is in the glb" % [st, clip])
		assert_true(p.has_animation(f.clip_for(st)), "%s resolves to a playable clip" % st)


func test_play_loops_and_returns() -> void:
	var f := _figure("totoy")
	await wait_process_frames(2)
	var p := f.anim_player()
	f.play("attack_light")
	assert_eq(f.state(), "attack_light")
	assert_true(f.busy_anim())
	assert_eq(p.current_animation, f.clip_for("attack_light"))
	await wait_seconds(f.clip_length("attack_light") + 0.1 + Figure.BLEND)
	assert_eq(p.current_animation, f.idle_clip(), "a one-shot returns to idle")
	assert_eq(f.state(), "idle")
	assert_false(f.busy_anim())
	f.play("run")
	await wait_seconds(f.clip_length("run") + 0.2)
	assert_eq(f.state(), "run")
	assert_eq(p.current_animation, f.clip_for("run"), "run keeps looping")
	assert_true(p.is_playing())


func test_unknown_state_falls_back_to_idle() -> void:
	var f := _figure("totoy")
	await wait_process_frames(1)
	f.play("run")
	f.play("nope")
	assert_eq(f.state(), "idle")
	assert_eq(f.anim_player().current_animation, f.idle_clip())
	assert_eq(f.clip_for("nope"), f.idle_clip())


func test_look_idle_clip() -> void:
	var f := _figure("ermitanyo", 1.25)
	assert_true(f.idle_clip().ends_with("Sit_Floor_Idle"), "the Ermitanyo idles sitting")


func test_toon_materials() -> void:
	var f := _figure("totoy")
	var meshes := _visible_meshes(f)
	assert_gt(meshes.size(), 0)
	for mi in meshes:
		for i in mi.get_surface_override_material_count():
			var m := mi.get_active_material(i) as ShaderMaterial
			assert_not_null(m, "%s surface %d is a ShaderMaterial" % [mi.name, i])
			if m != null:
				assert_eq(m.shader, Toon.TOON_SHADER, "%s uses the toon shader" % mi.name)
				assert_true(bool(m.get_shader_parameter("use_tex")), "%s samples its palette" % mi.name)
	var cape := _mesh(f, "Barbarian_Cape")
	var cm := cape.get_active_material(0) as ShaderMaterial
	assert_eq((cm.get_shader_parameter("albedo") as Color).to_html(false), "c8372d", "the cape is tinted red")
	var body := _mesh(f, "Barbarian_Body")
	var bm := body.get_active_material(0) as ShaderMaterial
	assert_eq(bm.get_shader_parameter("albedo") as Color, Color.WHITE, "untinted parts keep the palette")
	assert_null(body.material_override, "material_override stays free for wind-up colours")


func test_textured_material_cached() -> void:
	var tex := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	var a := Toon.textured(tex, Color.RED)
	assert_same(a, Toon.textured(tex, Color.RED))
	assert_ne(a, Toon.textured(tex, Color.BLUE))
	assert_ne(a, Toon.textured(tex, Color.RED, false))
	assert_not_null(a.next_pass, "outlined by default")


func test_slots() -> void:
	var f := _figure("totoy")
	for s in ["hand_l", "hand_r", "head", "chest"]:
		var n := f.slot(s)
		assert_true(n is BoneAttachment3D, "%s is a bone attachment" % s)
		assert_true(f.skeleton().is_ancestor_of(n), "%s is under the skeleton" % s)
	var rogue := _figure("nene")
	assert_true(rogue.slot("head") is BoneAttachment3D, "a model without a hat still gets a head slot")
	var ph := Figure.new()
	add_child_autofree(ph)
	ph.setup(Color.RED)
	assert_false(ph.is_model())
	assert_eq(ph.slot("hand_l"), ph, "a placeholder's slots are the figure itself")


func test_unknown_look_is_placeholder() -> void:
	var f := _figure("no_such_look")
	assert_false(f.is_model())
	assert_not_null(f.body())
	f.play("run")  # a no-op, no error
	assert_eq(f.state(), "")


func test_crouch_lowers_model_under_crawl_ceiling() -> void:
	var f := _figure("totoy", Hero.STAND_HEIGHT)
	f.set_crouch(true)
	assert_true(_height(f) <= Kit.CRAWL_CEILING - 0.05, "crouched: %.2f m" % _height(f))
	f.set_crouch(false)
	assert_almost_eq(_height(f), 1.1, 0.1, "standing again")


func test_flash_white_reaches_model_meshes() -> void:
	var f := _figure("totoy")
	var meshes := _visible_meshes(f)
	Feedback.flash_white(f)
	for mi in meshes:
		assert_not_null(mi.material_overlay, "%s flashes" % mi.name)
	await wait_seconds(0.15)
	for mi in meshes:
		assert_null(mi.material_overlay, "%s is cleared" % mi.name)
	var cape := _mesh(f, "Barbarian_Cape")
	assert_true((cape.get_active_material(0) as ShaderMaterial).shader == Toon.TOON_SHADER,
			"the look's materials survive the flash")
