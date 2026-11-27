extends GutTest
## Plan 4 Task 2: NPCs, in-level quests, quest items and traps, on the test-npc fixture with a
## fresh Game.save.

var level: Level
var _real_save: SaveGame


func before_each() -> void:
	_real_save = Game.save
	Game.save = SaveGame.new()
	await _load()


func after_each() -> void:
	get_tree().paused = false
	Game.save = _real_save


func _load() -> void:
	if level != null and is_instance_valid(level):
		for region in level.find_children("*", "NavigationRegion3D", true, false):
			(region as NavigationRegion3D).enabled = false
		level.queue_free()
		await wait_physics_frames(1)
	level = (load("res://scenes/level.tscn") as PackedScene).instantiate() as Level
	add_child_autofree(level)
	level.load_level("test-npc", "totoy")
	await wait_physics_frames(1)


func _obj(id: String) -> Node:
	return level.world.get_node_or_null("Objects/" + id)


## Talks to `id` and closes the dialogue (as the Skip button does).
func _talk(id: String) -> void:
	(_obj(id) as Npc).interact(level.hero)
	assert_not_null(level.dialogue_box, "the dialogue opens")
	assert_true(get_tree().paused, "the dialogue pauses the level")
	level.dialogue_box.skip()
	assert_null(level.dialogue_box, "and closes")


func test_fixture_validates() -> void:
	var errors := LayoutValidator.validate(LevelLayout.parse(Db.level("test-npc")))
	assert_eq(errors.size(), 0, "validator errors: %s" % ", ".join(errors))


func test_talk_accepts_offers() -> void:
	var npc := _obj("lola") as Npc
	assert_eq(npc.prompt(), "Talk")
	assert_true(npc.is_in_group("interactable"))
	assert_false(QuestBook.available(Game.save).has("s_lost_charm"), "not in Ermitanyo's journal")
	assert_false(QuestBook.state(Game.save, "s_lost_charm").accepted)
	_talk("lola")
	assert_false(get_tree().paused, "play resumes")
	assert_true(QuestBook.state(Game.save, "s_lost_charm").accepted, "the offered quest is accepted")
	assert_true(level.hud.toast_text().contains("Lola Ines's Charm"))
	var titles: Array = []
	for e in QuestBook.journal(Game.save):
		titles.append(str((e as Dictionary).id))
	assert_has(titles, "s_lost_charm", "and shows in the journal")


func test_talk_claims_completed() -> void:
	_talk("lola")
	(_obj("charm") as QuestItem).collect()
	assert_true(QuestBook.state(Game.save, "s_lost_charm").done, "the charm completes it at once")
	assert_has(Array(level.result.quest_items), "lost_charm")
	var gold := Game.save.wallet.gold
	_talk("lola")
	assert_true(QuestBook.state(Game.save, "s_lost_charm").claimed, "claimed on the next talk")
	assert_eq(Game.save.wallet.gold, gold + 60)
	assert_true(Charms.owned(Game.save, "heart_charm"), "the heart charm, given free")
	assert_true(level.hud.toast_text().contains("Quest complete"))
	_talk("lola")
	assert_eq(Game.save.wallet.gold, gold + 60, "paid once")


func test_talk_refused_during_attack() -> void:
	var npc := _obj("lola") as Npc
	var imp := level.spawn_enemy("forest_imp", npc.global_position + Vector3(3.0, 0.05, 2.0))
	await wait_physics_frames(1)
	imp.force_state("windup")
	assert_false(npc.can_talk(), "an enemy winding up within 8 m")
	assert_eq(npc.prompt(), "Not now")
	assert_false(HUD3D.prompt_enabled_for(npc), "the prompt is greyed")
	npc.interact(level.hero)
	assert_null(level.dialogue_box, "no dialogue mid-attack")
	assert_false(get_tree().paused)
	imp.force_state("attack")
	assert_false(npc.can_talk(), "attacking refuses too")
	imp.global_position = npc.global_position + Vector3(12.0, 0.05, 0.0)
	assert_true(npc.can_talk(), "a fight 12 m away doesn't")
	imp.force_state("recover")
	imp.global_position = npc.global_position + Vector3(3.0, 0.05, 2.0)
	assert_true(npc.can_talk(), "a recovering enemy nearby doesn't")
	_talk("lola")


func test_trap_disarm_counts() -> void:
	_talk("tonyo")
	var t := _obj("trap1") as Trap
	assert_eq(t.prompt(), "Disarm")
	t.interact(level.hero)
	assert_true(t.is_busy())
	assert_eq(int(level.result.interacts.get("trap", 0)), 0, "not before the 0.8 s disarm")
	await wait_seconds(Trap.DISARM_TIME + 0.2)
	assert_true(t.is_disarmed())
	assert_false(t.is_in_group("interactable"))
	assert_eq(int(level.result.interacts.get("trap", 0)), 1)
	assert_has(Array(level.result.opened), "trap1")
	assert_eq(int(QuestBook.state(Game.save, "s_hunter_trap").progress), 1)
	t.interact(level.hero)
	await wait_seconds(Trap.DISARM_TIME + 0.2)
	assert_eq(int(level.result.interacts.get("trap", 0)), 1, "a disarmed trap counts once")
	for id in ["trap2", "trap3"]:
		(_obj(id) as Trap).interact(level.hero)
	await wait_seconds(Trap.DISARM_TIME + 0.2)
	assert_true(QuestBook.state(Game.save, "s_hunter_trap").done, "three snares")
	var back := LevelResult.from_dict(level.result.to_dict())
	assert_eq(int(back.interacts.get("trap", 0)), 3, "interacts round-trip")


func test_quest_item_once() -> void:
	var q := _obj("charm") as QuestItem
	level.hero.global_position = q.global_position + Vector3.UP * 0.05
	await wait_physics_frames(3)
	assert_null(_obj("charm"), "collected on touch")
	assert_has(Array(level.result.quest_items), "lost_charm")
	assert_has(Array(level.result.opened), "charm")
	assert_eq(int(QuestBook.state(Game.save, "s_lost_charm").progress), 1, "counts before the quest is accepted")
	_talk("lola")
	assert_true(QuestBook.state(Game.save, "s_lost_charm").done, "accepting it later completes it")
	var r := level.result
	level.result = null
	r.outcome = "quit"
	Game.apply_result(r)
	assert_true(Campaign.is_taken(Game.save, "test-npc", "charm"))
	await _load()
	assert_null(_obj("charm"), "one-time through save.opened")


func test_tao_stall_opens_panel() -> void:
	_talk("tao")
	assert_not_null(level.tao_layer, "Tao's cart opens")
	assert_true(get_tree().paused, "over the paused level")
	assert_eq(level.tao_layer.find_children("*", "TaoPanel", true, false).size(), 1)
	level.close_tao()
	assert_null(level.tao_layer)
	assert_false(get_tree().paused, "closing resumes play")


func test_keepsake_chest_counts() -> void:
	var c := _obj("keepsake_chest") as Chest
	c.reveal(5.0)
	c.open()
	assert_has(Array(level.result.quest_items), "keepsake")
	assert_eq(int(QuestBook.state(Game.save, "s_keepsake").progress), 1)
