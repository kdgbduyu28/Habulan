extends GutTest
## Tester feedback on the web build (2026-11-29): lock-on on Tab steals browser focus, the far
## switch in 1-2 needed a lock to hit, and phone browsers hid the D-pad after every tap.

var level: Level


func after_each() -> void:
	get_tree().paused = false
	if level != null and is_instance_valid(level):
		level.queue_free()
	level = null


func _has_key(action: String, physical: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == physical:
			return true
	return false


func _has_mouse(action: String, button: MouseButton) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == button:
			return true
	return false


func test_lock_on_has_browser_safe_bindings() -> void:
	assert_true(_has_key("lock_on", KEY_TAB), "Tab still works on desktop and Android")
	assert_true(_has_key("lock_on", KEY_T), "T works in a browser, where Tab moves focus")
	assert_true(_has_mouse("lock_on", MOUSE_BUTTON_MIDDLE), "and the middle mouse button")


func _pier_level(hero_id: String) -> void:
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child(level)
	level.load_level("1-2", hero_id)
	await wait_physics_frames(2)
	level.hero.global_position = level.layout.world_pos(32.0, 21.0) + Vector3(0, 0.05, 0)
	level.hero.velocity = Vector3.ZERO
	await wait_physics_frames(1)


## Facing for a flat direction (-Z at facing 0), as HeroKit.hero_forward reads it.
func _facing_for(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func test_forward_assist_bends_toward_far_switch() -> void:
	await _pier_level("totoy")
	var sw := level.world.get_node("Objects/sw_far") as Node3D
	var from := level.hero.global_position + Vector3(0, 0.8, 0)
	var to_sw := sw.call("lock_point") as Vector3 - from
	var flat := Vector3(to_sw.x, 0, to_sw.z).normalized()
	level.hero.facing = _facing_for(flat.rotated(Vector3.UP, deg_to_rad(20.0)))
	var d: Vector3 = level.hero.kit.forward_assist(from, 10.0)
	assert_lt(rad_to_deg(d.angle_to(to_sw.normalized())), 1.0, "20 degrees off still aims at the switch")
	level.hero.facing = _facing_for(flat.rotated(Vector3.UP, deg_to_rad(40.0)))
	d = level.hero.kit.forward_assist(from, 10.0)
	assert_lt(d.distance_to(level.hero.kit.hero_forward()), 0.001, "40 degrees off: straight ahead")


func test_forward_assist_respects_setting() -> void:
	await _pier_level("totoy")
	var was: Variant = SaveGame.setting("aim_assist", true)
	Game.save.settings["aim_assist"] = false
	var sw := level.world.get_node("Objects/sw_far") as Node3D
	var from := level.hero.global_position + Vector3(0, 0.8, 0)
	var to_sw := sw.call("lock_point") as Vector3 - from
	level.hero.facing = _facing_for(Vector3(to_sw.x, 0, to_sw.z).normalized().rotated(Vector3.UP, deg_to_rad(10.0)))
	var d: Vector3 = level.hero.kit.forward_assist(from, 10.0)
	Game.save.settings["aim_assist"] = was
	assert_lt(d.distance_to(level.hero.kit.hero_forward()), 0.001, "assist off: straight ahead")


func test_unlocked_lid_hits_far_switch() -> void:
	await _pier_level("totoy")
	var sw := level.world.get_node("Objects/sw_far") as Node3D
	var to_sw := sw.global_position - level.hero.global_position
	# 15 degrees off, as an 8-way keyboard or stick leaves it, and no lock-on.
	level.hero.facing = _facing_for(Vector3(to_sw.x, 0, to_sw.z).normalized().rotated(Vector3.UP, deg_to_rad(15.0)))
	assert_null(level.hero.lock_target)
	var e := InputEventAction.new()
	e.action = "skill"
	e.pressed = true
	Input.parse_input_event(e)
	await wait_physics_frames(2)
	e = InputEventAction.new()
	e.action = "skill"
	e.pressed = false
	Input.parse_input_event(e)
	await wait_seconds(1.2)
	assert_true(sw.call("is_active"), "the lid finds the switch without a lock")


func test_synthesized_mouse_after_tap_keeps_dpad() -> void:
	var tc := TouchControls3D.new("Guard", "Skill")
	add_child_autofree(tc)
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(100, 500)
	t.pressed = true
	tc._input(t)
	t = InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(100, 500)
	t.pressed = false
	tc._input(t)
	assert_true(tc.visible, "a tap shows the D-pad")
	var m := InputEventMouseButton.new()
	m.device = 0
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = Vector2(100, 500)
	tc._input(m)
	assert_true(tc.visible, "the browser's fake click right after the tap doesn't hide it")
	tc._last_touch_ms = Time.get_ticks_msec() - 5000
	tc._input(m)
	assert_false(tc.visible, "a real mouse later still switches to keyboard/mouse mode")
