extends GutTest


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	return r


func _clear(stage: String, hero := "nene") -> Dictionary:
	return {"type": "clear", "stage": stage, "hero": hero}


func test_clear_completes_main() -> void:
	var save := SaveGame.new()
	var done := Quests.record(save, _clear("1-1"))
	assert_true(done.has("m1"))
	assert_true(Quests.state(save, "m1").done)


func test_requires_blocks_progress() -> void:
	var save := SaveGame.new()
	Quests.record(save, _clear("1-2"))
	assert_false(Quests.state(save, "m2").done)
	assert_false(Quests.visible(save).any(func(e): return e.id == "m2"))


func test_kill_counter_accumulates() -> void:
	var save := SaveGame.new()
	var a := Quests.record(save, {"type": "kills", "enemy": "bat", "count": 30})
	var b := Quests.record(save, {"type": "kills", "enemy": "bat", "count": 30})
	var c := Quests.record(save, {"type": "kills", "enemy": "bat", "count": 30})
	assert_false(a.has("s_bats"))
	assert_true(b.has("s_bats"))
	assert_false(c.has("s_bats"))
	assert_eq(Quests.state(save, "s_bats").progress, 50)


func test_claim_pays_once() -> void:
	var save := SaveGame.new()
	Quests.record(save, _clear("1-1"))
	var r := Quests.claim(save, "m1", _rng())
	assert_eq(r.coins, 50)
	assert_eq(save.coins, 50)
	assert_eq(Quests.claim(save, "m1", _rng()), {})
	assert_eq(save.coins, 50)


func test_world_stars_from_progress() -> void:
	var save := SaveGame.new()
	for id in ["1-1", "1-2", "1-3", "1-4", "1-B"]:
		save.progress.stars[id] = [true, true, true]
	var done := Quests.record(save, {"type": "villagers", "count": 0})
	assert_true(done.has("s_world1"))
	assert_true(done.has("s_star_13"))


func test_epic_item_reward_and_xp() -> void:
	var save := SaveGame.new()
	save.quests["s_world1"] = {"progress": 15, "done": true, "claimed": false}
	var r := Quests.claim(save, "s_world1", _rng())
	assert_eq(r.item.rarity, 2)
	assert_eq(save.stash.size(), 1)
	save.quests["s_nene"] = {"progress": 1, "done": true, "claimed": false}
	var before := save.roster.hero("nene").xp
	Quests.claim(save, "s_nene", _rng())
	assert_true(save.roster.hero("nene").xp != before or save.roster.hero("nene").level > 1)
