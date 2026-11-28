extends GutTest
## Art pass Task 3: villagers, the Ermitanyo, Tao and the lobby heroes wear KayKit looks; lobby
## figures animate while the tree is paused, level figures freeze.

var _real_save: SaveGame
var _real_hero := ""


func before_each() -> void:
	_real_save = Game.save
	_real_hero = Game.selected_hero
	Game.save = SaveGame.new()
	Game.selected_hero = "totoy"
	Game.reopen_map = false


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save
	Game.selected_hero = _real_hero
	Game.reopen_map = false


func _lobby() -> Lobby3D:
	Game.save.seen["intro"] = true
	var l := (load("res://scenes/lobby3d.tscn") as PackedScene).instantiate() as Lobby3D
	add_child_autofree(l)
	return l


func _level(id: String, hero_id := "totoy") -> Level:
	var lv := (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(lv)
	lv.load_level(id, hero_id)
	await wait_physics_frames(2)
	return lv


## Waits real seconds while the tree is paused (GUT's own waits tick in a pausable node).
func _paused_wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _seat_fig(l: Lobby3D, id: String) -> Figure:
	return (l.seats[id] as Node3D).get_node("Figure") as Figure


func test_npc_uses_look() -> void:
	var lv: Level = await _level("test-npc")
	var lola := lv.world.get_node("Objects/lola") as Npc
	var tonyo := lv.world.get_node("Objects/tonyo") as Npc
	var lf := lola.get_node("Figure") as Figure
	var tf := tonyo.get_node("Figure") as Figure
	assert_true(lf.is_model(), "a marker look gives a model")
	assert_eq(lf.look_id, "villager_a")
	assert_false(tf.is_model(), "no look: the placeholder in the marker colour")
	for region in lv.find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).enabled = false


func test_unknown_npc_look_falls_back() -> void:
	var npc := Npc.new()
	add_child_autofree(npc)
	npc.setup({"id": "x", "type": "npc", "look": "no_such_look", "color": "#a0607a"})
	assert_false((npc.get_node("Figure") as Figure).is_model())


func test_lobby_heroes_sit() -> void:
	var l := _lobby()
	await wait_process_frames(2)
	var props := {"totoy": ["Stick", "Lid"], "nene": ["Slingshot", "Pouch"], "teks": ["Cap", "Cards"]}
	for id in Db.HERO_IDS:
		var fig := _seat_fig(l, id)
		assert_true(fig.is_model(), "%s's seat has a model" % id)
		for p: String in props[id]:
			assert_eq(fig.find_children(p, "", true, false).size(), 1, "%s holds one %s" % [id, p])
		if id == l.selected():
			assert_true(["idle", "cheer"].has(fig.state()), "the selected hero stands")
		else:
			assert_eq(fig.state(), "sit", "%s sits" % id)
			assert_eq(fig.anim_player().current_animation, fig.clip_for("sit"))
	l.select_hero("teks")
	assert_eq(_seat_fig(l, "teks").state(), "cheer", "a fresh pick cheers")
	assert_eq(_seat_fig(l, "totoy").state(), "sit", "the previous pick sits back down")
	await wait_seconds(_seat_fig(l, "teks").clip_length("cheer") + 0.3)
	assert_eq(_seat_fig(l, "teks").state(), "idle", "then idles")


func test_lobby_seat_idle_plays_while_paused() -> void:
	var l := _lobby()
	await wait_process_frames(3)
	var fig := _seat_fig(l, "nene")
	var p := fig.anim_player()
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS, "lobby players run while paused")
	get_tree().paused = true
	var before := p.current_animation_position
	await _paused_wait(0.3)
	assert_ne(p.current_animation_position, before, "the lobby keeps animating under a dialogue")
	get_tree().paused = false

	var lv: Level = await _level("dev-room")
	var hp := lv.hero.figure.anim_player()
	assert_eq(hp.process_mode, Node.PROCESS_MODE_PAUSABLE)
	get_tree().paused = true
	var at := hp.current_animation_position
	await _paused_wait(0.3)
	assert_eq(hp.current_animation_position, at, "a paused level freezes the hero's clip")
	get_tree().paused = false
	for region in lv.find_children("*", "NavigationRegion3D", true, false):
		(region as NavigationRegion3D).enabled = false


func test_ermitanyo_and_tao_models() -> void:
	var l := _lobby()
	var erm := (l.npcs["ermitanyo"] as Node3D).get_node("Figure") as Figure
	var tao := (l.npcs["tao"] as Node3D).get_node("Figure") as Figure
	assert_true(erm.is_model())
	assert_eq(erm.look_id, "ermitanyo")
	assert_true(tao.is_model())
	assert_eq(tao.look_id, "tao")
	assert_eq(erm.find_children("Staff", "", true, false).size(), 1, "the Ermitanyo keeps his staff")
