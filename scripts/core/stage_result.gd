class_name StageResult
extends RefCounted
## Settles a finished stage attempt (RunState) into the SaveGame. Attempts and kills
## are always recorded; only a clear pays out.

## outcome is "clear", "quit" or "fail". Returns
## {outcome, coins, xp, levels_gained, stars, new_stars, crystals, items, first_clear, quests_completed}.
static func settle(save: SaveGame, run: RunState, outcome: String, rng: RandomNumberGenerator) -> Dictionary:
	var result := {
		"outcome": outcome, "coins": 0, "xp": 0, "levels_gained": 0,
		"stars": [false, false, false], "new_stars": 0, "crystals": 0,
		"items": [], "first_clear": false, "quests_completed": [],
	}
	_record_stats(save, run, outcome)
	for id in run.kills:
		save.bestiary[str(id)] = true
	if outcome != "clear":
		_record_quests(save, run, false, result)
		return result

	var layout := StageLayout.from_dict(Db.stage(run.stage_id))
	var prog := save.progress
	var first_clear := not prog.cleared.has(run.stage_id)
	result.first_clear = first_clear

	# Coins
	var coins: int = run.coins + int(layout.rewards.coins)

	# XP
	var xp: int = int(layout.rewards.xp)
	for id in run.kills:
		xp += int(run.kills[id]) * int(Db.enemy(str(id)).get("xp", 0))
	result.xp = xp
	var hero := save.roster.hero(run.hero_id)
	if hero != null:
		var before := hero.level
		var res := XpCurve.add(hero.level, hero.xp, xp)
		hero.level = res.x
		hero.xp = res.y
		result.levels_gained = hero.level - before

	# Stars and crystals
	var got: Array = [true, run.deaths == 0, run.villagers_freed >= layout.villager_count()]
	var was_perfect := prog.star_count(run.stage_id) == 3
	result.new_stars = prog.merge_stars(run.stage_id, got)
	result.stars = got
	var crystals: int = run.crystals
	if first_clear:
		crystals += int(layout.rewards.first_clear_crystals)
	if not was_perfect and prog.star_count(run.stage_id) == 3:
		crystals += 1
	result.crystals = crystals

	# Reward-room chest
	if layout.reward_room:
		var item := LootRoller.new(rng).roll_chest(Db.stage(run.stage_id), run.hero_id)
		if item != null:
			if save.stash.is_full():
				coins += Shop.sell_price(item)
			else:
				save.stash.add(item)
				result.items.append(item)

	result.coins = coins
	save.coins += coins
	save.crystals += crystals
	prog.cleared[run.stage_id] = true
	for sid in run.secrets_found:
		prog.secrets[str(sid)] = true
	_record_quests(save, run, true, result)
	return result


static func _record_stats(save: SaveGame, run: RunState, outcome: String) -> void:
	var raw: Variant = save.stage_stats.get(run.stage_id, {})
	var st: Dictionary = raw if raw is Dictionary else {}
	var heroes_raw: Variant = st.get("heroes", {})
	var heroes: Dictionary = heroes_raw if heroes_raw is Dictionary else {}
	heroes[run.hero_id] = int(heroes.get(run.hero_id, 0)) + 1
	var clears := int(st.get("clears", 0))
	var total := float(st.get("clear_time_total", 0.0))
	var best := float(st.get("best_time", 0.0))
	if outcome == "clear":
		clears += 1
		total += run.elapsed
		if best <= 0.0 or run.elapsed < best:
			best = run.elapsed
	save.stage_stats[run.stage_id] = {
		"attempts": int(st.get("attempts", 0)) + 1,
		"clears": clears,
		"deaths": int(st.get("deaths", 0)) + run.deaths,
		"clear_time_total": total,
		"best_time": best,
		"heroes": heroes,
	}


## Kills and villagers count on every outcome; the clear event only on a clear.
## Called after stars/progress are merged so star goals see the new stars.
static func _record_quests(save: SaveGame, run: RunState, cleared: bool, result: Dictionary) -> void:
	var done: Array = []
	if cleared:
		done.append_array(Quests.record(save, {"type": "clear", "stage": run.stage_id, "hero": run.hero_id}))
	for id in run.kills:
		done.append_array(Quests.record(save, {"type": "kills", "enemy": str(id), "count": int(run.kills[id])}))
	if run.villagers_freed > 0:
		done.append_array(Quests.record(save, {"type": "villagers", "count": run.villagers_freed}))
	for q in done:
		if not result.quests_completed.has(q):
			result.quests_completed.append(q)
