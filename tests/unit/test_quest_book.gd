extends GutTest
## QuestBook: the main chain, hero trials, counted goals, claiming, red dots, dev rooms.


func _result(level_id: String, hero: String, outcome := "clear", damage := 0) -> LevelResult:
	var r := LevelResult.make(level_id, hero)
	r.outcome = outcome
	r.damage_taken_q = damage
	return r


## Applies like Game.finish_level: the result first, then the quest record.
func _finish(s: SaveGame, r: LevelResult) -> Array:
	r.apply(s)
	return QuestBook.record(s, r)


func test_data_shape() -> void:
	var q := Db.quests()
	for i in 6:
		var id := "m%d" % (i + 1)
		assert_true(q.has(id), id)
		assert_eq(str(q[id].kind), "main")
		assert_true(bool(q[id].auto_accept), id)
		assert_between(int(q[id].reward.xp), 60, 120, id)
		assert_gt(int(q[id].reward.gold), 0, id)
	assert_eq(str(q.m1.goal.level), "1-1")
	assert_eq(str(q.m6.goal.level), "1-B")
	assert_eq(str(q.m6.requires), "m5")
	for id in ["r_imps", "r_wood", "r_extras", "t_totoy", "t_nene", "t_teks"]:
		assert_true(q.has(id), id)
	for id in q:
		assert_lt(int(q[id].reward.get("gold", 0)), 150, "%s reward under 150 gold" % id)
	assert_eq(Db.folklore().size(), 3)
	for kind in Db.enemies():
		assert_ne(str(Db.enemy(kind).get("lore", "")), "", "%s has lore" % kind)
	assert_eq(Db.enemies().size(), 7)


func test_main_chain_auto_accepts_next() -> void:
	var s := SaveGame.new()
	QuestBook.refresh(s)
	assert_true(bool(QuestBook.state(s, "m1").accepted), "m1 is accepted from the start")
	assert_false(bool(QuestBook.state(s, "m2").accepted), "m2 waits for m1")
	assert_eq(_finish(s, _result("1-1", "nene")), ["m1"])
	assert_true(bool(QuestBook.state(s, "m1").done))
	assert_true(bool(QuestBook.state(s, "m2").accepted), "the next main quest is auto-accepted")
	assert_false(bool(QuestBook.state(s, "m2").done), "the 1-1 result doesn't count for 1-2")
	assert_false(bool(QuestBook.state(s, "t_totoy").accepted), "trials are offered, not forced")
	assert_true(QuestBook.available(s).has("t_totoy"), "1-1 done offers Totoy's trial")
	assert_eq(_finish(s, _result("1-2", "nene", "quit")), [], "quitting doesn't clear")


func test_trial_no_damage_fails_with_damage() -> void:
	var s := SaveGame.new()
	_finish(s, _result("1-1", "nene"))
	assert_true(QuestBook.accept(s, "t_totoy"))
	assert_false(QuestBook.accept(s, "t_totoy"), "accepted once")
	_finish(s, _result("1-1", "totoy", "clear", 1))
	assert_false(bool(QuestBook.state(s, "t_totoy").done), "one quarter of damage fails it")
	_finish(s, _result("1-1", "nene", "clear", 0))
	assert_false(bool(QuestBook.state(s, "t_totoy").done), "it must be Totoy")
	assert_eq(_finish(s, _result("1-1", "totoy", "clear", 0)), ["t_totoy"])
	assert_false(QuestBook.accept(s, "t_teks"), "Teks's trial isn't offered before m3")


func test_defeat_counts_accumulate() -> void:
	var s := SaveGame.new()
	assert_true(QuestBook.accept(s, "r_imps"))
	assert_true(QuestBook.accept(s, "r_wood"))
	var a := _result("1-1", "totoy", "quit")
	for i in 9:
		a.add_kill("forest_imp", 1)
	a.add_kill("shadow_bat", 1)
	a.add_find("wood", 12)
	_finish(s, a)
	assert_eq(int(QuestBook.state(s, "r_imps").progress), 9)
	assert_eq(int(QuestBook.state(s, "r_wood").progress), 12)
	var b := _result("1-2", "nene", "quit")
	for i in 8:
		b.add_kill("forest_imp", 1)
	b.add_find("wood", 8)
	assert_eq(_finish(s, b), ["r_imps", "r_wood"])
	assert_eq(int(QuestBook.state(s, "r_imps").progress), 15, "progress stops at the goal")
	assert_true(bool(QuestBook.state(s, "r_wood").done))


func test_claim_once() -> void:
	var s := SaveGame.new()
	_finish(s, _result("1-1", "totoy"))
	var gold := s.wallet.gold
	var xp_before := s.profile.level * 1000 + s.profile.xp
	var reward := QuestBook.claim(s, "m1")
	assert_eq(int(reward.gold), 40)
	assert_eq(s.wallet.gold, gold + 40)
	assert_gt(s.profile.level * 1000 + s.profile.xp, xp_before, "the XP reward went to the profile")
	assert_true(bool(QuestBook.state(s, "m1").claimed))
	assert_eq(QuestBook.claim(s, "m1"), {}, "claimed once")
	assert_eq(s.wallet.gold, gold + 40)
	assert_eq(QuestBook.claim(s, "m2"), {}, "not done: nothing to claim")
	var c := SaveGame.new()
	c.extras = {"1-1:a": true, "1-2:b": true, "1-3:c": true}
	assert_true(QuestBook.accept(c, "r_extras"))
	assert_true(bool(QuestBook.state(c, "r_extras").done), "three extras already found")
	QuestBook.claim(c, "r_extras")
	assert_true(Charms.owned(c, "wind_charm"), "a charm reward goes to the owned charms")


func test_dot_when_claimable() -> void:
	var s := SaveGame.new()
	assert_true(QuestBook.has_dot(s), "regional quests are waiting to be accepted")
	for id in QuestBook.available(s):
		QuestBook.accept(s, str(id))
	assert_false(QuestBook.has_dot(s), "nothing to accept or claim")
	_finish(s, _result("1-1", "totoy"))
	assert_true(QuestBook.has_dot(s), "m1 can be claimed")
	QuestBook.claim(s, "m1")
	for id in QuestBook.available(s):
		QuestBook.accept(s, str(id))
	assert_false(QuestBook.has_dot(s))


func test_dev_room_results_ignored_for_level_goals() -> void:
	var s := SaveGame.new()
	QuestBook.refresh(s)
	for id in Db.DEV_LEVELS:
		assert_eq(_finish(s, _result(id, "totoy")), [], "%s doesn't clear quests" % id)
	assert_false(bool(QuestBook.state(s, "m1").done))
	var r := _result("dev-room", "totoy")
	r.level_id = "dev-room"
	assert_true(QuestBook.accept(s, "r_imps"))
	r.add_kill("forest_imp", 1)
	r.add_find("wood", 5)
	assert_true(QuestBook.accept(s, "r_wood"))
	assert_eq(_finish(s, r), [])
	assert_eq(int(QuestBook.state(s, "r_imps").progress), 0, "dev-room kills count toward no quest")
	assert_eq(int(QuestBook.state(s, "r_wood").progress), 0, "nor dev-room finds")
	assert_eq(int(s.bestiary.forest_imp), 1, "the bestiary still records the kill")


func test_buy_upgrade_event() -> void:
	var s := SaveGame.new()
	assert_eq(QuestBook.record_event(s, {"type": "buy_upgrade"}), [], "no buy_upgrade quest in World 1")
	s.wallet.add("gold", 500)
	s.wallet.add("wood", 10)
	assert_true(Upgrades.buy(s, "arnis_grip"), "buying sends the event without errors")


func test_bestiary_after_first_kill() -> void:
	var s := SaveGame.new()
	assert_eq(QuestBook.bestiary(s), [])
	var r := _result("1-1", "totoy", "quit")
	r.add_kill("shadow_bat", 1)
	r.add_folklore("page_shadow")
	r.apply(s)
	var b := QuestBook.bestiary(s)
	assert_eq(b.size(), 1)
	assert_eq(str(b[0].kind), "shadow_bat")
	assert_ne(str(b[0].lore), "")
	assert_eq(QuestBook.folklore_pages(s).size(), 1)
