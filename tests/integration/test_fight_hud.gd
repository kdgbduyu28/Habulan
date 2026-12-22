extends GutTest
## The fight HUD: enemy hp bars, boss strip, wind-up arrows, hearts, toasts, damage numbers,
## quick chips and the touch buttons' art.

var _real_save: SaveGame
var level: Level = null


class Foe:
	extends Node3D
	var hp := 100
	var max_hp := 100
	var poise := 20
	var max_poise := 20
	var kind := "forest_imp"
	var st := "idle"
	var hidden := false
	var alive := true
	func state() -> String: return st
	func is_alive() -> bool: return alive
	func is_hidden() -> bool: return hidden
	func lock_point() -> Vector3: return global_position


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()


func after_each() -> void:
	Game.save = _real_save
	level = null


func _foe(at := Vector3(0, 0, -5)) -> Foe:
	var f := Foe.new()
	add_child_autofree(f)
	f.global_position = at
	return f


func _yes(_n: Node3D) -> bool:
	return true


func _no(_n: Node3D) -> bool:
	return false


func _tick(b: EnemyBars, nodes: Array, seconds: float, locked: Variant = null, boss: Variant = null,
		mode := "combat", sight := Callable()) -> void:
	var s := sight if sight.is_valid() else _yes
	for i in ceili(seconds / 0.05):
		b.tick(0.05, nodes, locked, boss, Vector3.ZERO, mode, s)


func _level(hero := "totoy") -> Level:
	level = Level.new()
	add_child_autofree(level)
	level.load_level("dev-enemies", hero)
	return level


# --- enemy bars -------------------------------------------------------------------------------

func test_bar_shows_in_combat_and_goes_quiet() -> void:
	var b := EnemyBars.new()
	var f := _foe()
	_tick(b, [f], 0.5)
	assert_false(b.is_shown(f), "it hasn't noticed anyone")
	f.st = "chase"
	_tick(b, [f], 0.5)
	assert_true(b.is_shown(f), "noticed")
	f.st = "idle"
	_tick(b, [f], EnemyBars.QUIET_TIME - 0.5)
	assert_true(b.is_shown(f), "still within the quiet time")
	_tick(b, [f], 1.2)
	assert_false(b.is_shown(f), "4 s quiet")
	f.hp = 60
	_tick(b, [f], 0.5)
	assert_true(b.is_shown(f), "a hit shows it again")


func test_bar_modes() -> void:
	var b := EnemyBars.new()
	var f := _foe()
	_tick(b, [f], 0.5, null, null, "always")
	assert_true(b.is_shown(f), "always")
	var c := EnemyBars.new()
	f.st = "chase"
	_tick(c, [f], 0.5, null, null, "locked")
	assert_false(c.is_shown(f), "locked only")
	_tick(c, [f], 0.5, f, null, "locked")
	assert_true(c.is_shown(f))
	assert_true(c.entry_for(f).locked, "the larger bar")
	assert_eq(c.entry_for(f).title, "Forest Imp")


func test_no_bar_for_the_boss_a_hidden_wisp_or_a_double() -> void:
	var b := EnemyBars.new()
	var f := _foe()
	f.st = "chase"
	_tick(b, [f], 0.5, f, f)
	assert_false(b.is_shown(f), "the boss bar already follows it")
	_tick(b, [f], 0.5)
	assert_true(b.is_shown(f))
	f.hidden = true
	_tick(b, [f], 0.05)
	assert_false(b.is_shown(f), "gone the moment it hides")
	f.hp = 10
	_tick(b, [f], 0.5, null, null, "always")
	assert_false(b.is_shown(f), "even when hit")
	var d := ShadowDouble.new()
	assert_false(EnemyBars.can_have_bar(d), "a bar would tell a double from the Aswang")
	d.free()


func test_bar_hides_behind_walls_and_rays_are_limited() -> void:
	var b := EnemyBars.new()
	var list: Array = []
	for i in 10:
		var f := _foe(Vector3(i, 0, -5))
		f.st = "chase"
		list.append(f)
	var calls := [0]
	b.tick(0.05, list, null, null, Vector3.ZERO, "combat", func(_n: Node3D) -> bool:
		calls[0] += 1
		return true)
	assert_eq(calls[0], EnemyBars.RAYS_PER_TICK, "a few sight checks a tick")
	_tick(b, list, 1.0)
	assert_eq(b.shown().size(), 10, "everyone gets their turn")
	_tick(b, list, 1.5, null, null, "combat", _no)
	assert_eq(b.shown().size(), 0, "all behind a wall")


func test_trail_follows_the_damage() -> void:
	var t := EnemyBars.Strip.new()
	assert_true(t.update(0.5, 0.05))
	assert_almost_eq(t.frac, 0.5, 0.001)
	assert_almost_eq(t.shown, 1.0, 0.001, "the pale strip waits")
	assert_gt(t.flash, 0.0, "white flash")
	for i in 40:
		assert_false(t.update(0.5, 0.05))
	assert_almost_eq(t.shown, 0.5, 0.001, "then it catches up")
	assert_eq(t.flash, 0.0)
	t.update(0.9, 0.05)
	assert_almost_eq(t.shown, 0.9, 0.001, "healing never leaves a strip behind the fill")


func test_stagger_line_fills_and_survives_the_reset() -> void:
	var b := EnemyBars.new()
	var f := _foe()
	f.st = "chase"
	f.poise = 5
	_tick(b, [f], 0.1)
	assert_almost_eq(b.entry_for(f).stagger, 0.75, 0.001)
	f.poise = 20  # it broke: poise is full again
	f.st = "stagger"
	_tick(b, [f], 0.1)
	assert_eq(b.entry_for(f).stagger, 1.0, "full while staggered")
	f.st = "chase"
	_tick(b, [f], 0.1)
	assert_eq(b.entry_for(f).stagger, 0.0)
	f.max_poise = 1
	_tick(b, [f], 0.1)
	assert_eq(b.entry_for(f).stagger, -1.0, "any hit staggers it: no line")


func test_dead_and_freed_enemies() -> void:
	var b := EnemyBars.new()
	var f := _foe()
	var g := Foe.new()
	add_child(g)
	f.st = "chase"
	g.st = "chase"
	_tick(b, [f, g], 0.5, g)
	assert_eq(b.shown().size(), 2)
	g.free()
	_tick(b, [f, g], 0.05, g, g)
	assert_eq(b.shown().size(), 1, "a freed one just goes")
	f.hp = 0
	f.alive = false
	_tick(b, [], 0.1)
	assert_true(b.is_shown(f), "the killing blow drains the bar")
	_tick(b, [], EnemyBars.DEATH_LINGER + 0.1)
	assert_eq(b.shown().size(), 0)


func test_real_enemy_bar_in_a_level() -> void:
	_level()
	await wait_physics_frames(3)
	var e := level.spawn_enemy("root_husk", level.hero.global_position + Vector3(0, 0, -2.5))
	assert_eq(e.max_poise, 60)
	await wait_physics_frames(2)
	assert_gt(e.bar_point().y, e.lock_point().y, "over the head")
	var info := HitInfo.new()
	info.damage = 10
	info.stagger = 20
	info.team = "hero"
	e.take_hit(info)
	await wait_physics_frames(2)
	var entry := level.hud.bars.entry_for(e)
	assert_not_null(entry)
	assert_almost_eq(entry.trail.frac, 70.0 / 80.0, 0.001)
	assert_almost_eq(entry.stagger, 1.0 / 3.0, 0.001)
	level.lock_on._set_target(e)
	await wait_physics_frames(2)
	assert_true(entry.locked)
	level.hud.show_boss("Husk", e)
	await wait_physics_frames(2)
	assert_false(level.hud.bars.is_shown(e))
	var before := level.hud.boss_trail().frac
	e.take_hit(info)
	await wait_physics_frames(2)
	assert_lt(level.hud.boss_trail().frac, before, "the boss strip follows it")
	assert_gt(level.hud.boss_trail().shown, level.hud.boss_trail().frac)
	assert_gt(level.hud.boss_trail().flash, 0.0, "white flash per hit")


# --- wind-up arrows -----------------------------------------------------------------------------

func test_windup_threats() -> void:
	var f := _foe(Vector3(0, 0, 5))
	assert_eq(WindupArrows.threats([f], Vector3.ZERO).size(), 0)
	f.st = "windup"
	assert_eq(WindupArrows.threats([f], Vector3.ZERO).size(), 1)
	f.st = "screech"
	assert_eq(WindupArrows.threats([f], Vector3.ZERO).size(), 1, "the Aswang's tell")
	f.global_position = Vector3(0, 0, 40)
	assert_eq(WindupArrows.threats([f], Vector3.ZERO).size(), 0, "too far to matter")


func test_windup_arrow_places() -> void:
	var size := Vector2(1280, 720)
	var cam := Transform3D.IDENTITY  # looking down -Z
	var behind := WindupArrows.edge_spot(WindupArrows.direction(cam, Vector3(0, 0, 5)), size)
	assert_almost_eq(behind.x, 640.0, 1.0)
	assert_gt(behind.y, 600.0, "behind: the bottom edge")
	var right := WindupArrows.edge_spot(WindupArrows.direction(cam, Vector3(9, 0, -1)), size)
	assert_almost_eq(right.x, size.x - WindupArrows.SIDE, 1.0)
	var left := WindupArrows.edge_spot(WindupArrows.direction(cam, Vector3(-9, 0, 1)), size)
	assert_almost_eq(left.x, WindupArrows.SIDE, 1.0)
	var touch := WindupArrows.edge_spot(WindupArrows.direction(cam, Vector3(9, 0, 1)), size, true)
	assert_lte(touch.x, size.x - WindupArrows.TOUCH_RIGHT, "clear of the touch buttons")


# --- hearts, numbers, toasts, chips ---------------------------------------------------------------

func test_hearts_flash_and_low_health() -> void:
	_level()
	await wait_physics_frames(3)
	assert_eq(level.hud.portrait_id(), "totoy")
	assert_false(level.hud.losing_hearts())
	assert_false(level.hud.low_health())
	level.hero.vitals.quarters = 4
	await wait_process_frames(2)
	assert_true(level.hud.losing_hearts())
	assert_true(level.hud.low_health(), "one heart left")
	Game.save.settings["low_health_pulse"] = false
	assert_false(level.hud.low_health(), "the setting turns it off")
	await wait_seconds(HUD3D.LOSS_TIME + 0.1)
	assert_false(level.hud.losing_hearts())


func test_heavy_numbers_are_bigger_and_gold() -> void:
	_level()
	await wait_physics_frames(2)
	var a := HUD3D.damage_number(level.hero, Vector3.ZERO, 10)
	var b := HUD3D.damage_number(level.hero, Vector3.ZERO, 25, true)
	assert_not_null(a, "on by default for a new save")
	assert_gt(b.font_size, a.font_size)
	assert_eq(b.modulate.to_html(false), HUD3D.HEAVY_GOLD.to_html(false))


func test_toasts_stack_to_three() -> void:
	var h := HUD3D.new()
	add_child_autofree(h)
	for t in ["one", "two", "three", "four"]:
		h.toast(t)
	assert_eq(h.toast_list(), PackedStringArray(["two", "three", "four"]))
	assert_eq(h.toast_text(), "four", "the newest")
	h.toast("four")
	assert_eq(h.toast_list().size(), 3, "a repeat counts up instead")
	h.toast("long", 5.0)
	await wait_seconds(2.2)
	assert_eq(h.toast_list(), PackedStringArray(["long"]), "each runs out by itself")


func test_empty_quick_ring_is_touch_only() -> void:
	var h := HUD3D.new()
	add_child_autofree(h)
	h._device = "kbd"
	assert_false(h.quick_chip_shown({"id": ""}))
	assert_true(h.quick_chip_shown({"id": "rice_cake", "count": 1}))
	h._device = "touch"
	assert_true(h.quick_chip_shown({"id": ""}))
	assert_eq(h.quick_chip_rect(Vector2(1280, 720), 0), TouchControls3D.quick_rect(Vector2(1280, 720), 0),
			"under its touch button")


func test_touch_button_art_follows_the_hero() -> void:
	var t := TouchControls3D.new("Guard", "Lid")
	assert_eq([t.icon_for("guard"), t.icon_for("skill"), t.icon_for("interact")], ["guard", "lid", "use"])
	t.set_labels({"guard": "Aim", "skill": "Ammo"})
	assert_eq([t.icon_for("guard"), t.icon_for("skill")], ["aim", "slingshot"])
	assert_eq(t.label_for("guard"), "Aim")
	for id in ["attack", "dodge", "jump", "lock", "guard", "skill", "interact", "pause"]:
		assert_not_null(UiKit.icon(t.icon_for(id)), id)
	t.free()
