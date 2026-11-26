class_name Quests
extends RefCounted
## Ermitanyo's quests: progress from stage events, listing and claiming.
## State per quest lives in save.quests[id] = {progress, done, claimed}.

const RARITY := {"common": 0, "rare": 1, "epic": 2, "legendary": 3}
const REWARD_STAGE := "1-B"
const REWARD_ITEM_LEVEL := 1  # was data/stages/1-B.json item_level


static func state(save: SaveGame, id: String) -> Dictionary:
	var raw: Variant = save.quests.get(id, {})
	var s: Dictionary = raw if raw is Dictionary else {}
	return {
		"progress": int(s.get("progress", 0)),
		"done": bool(s.get("done", false)),
		"claimed": bool(s.get("claimed", false)),
	}


static func _open(save: SaveGame, def: Dictionary) -> bool:
	var req := str(def.get("requires", ""))
	return req == "" or bool(state(save, req).claimed)


static func _target(goal: Dictionary) -> int:
	match str(goal.get("type", "")):
		"free_villagers", "kill":
			return int(goal.get("count", 1))
		"stage_stars", "world_stars":
			return int(goal.get("stars", 1))
	return 1


## Applies an event ({type: clear|kills|villagers, ...}) and re-evaluates star goals.
## Returns the ids of quests that became done by this call.
static func record(save: SaveGame, event: Dictionary) -> Array:
	return _evaluate(save, event)


## Re-evaluates the state-based goals (cleared stages, stars) without an event.
## Call when the quest board opens. Returns the ids newly done.
static func refresh(save: SaveGame) -> Array:
	return _evaluate(save, {})


static func _evaluate(save: SaveGame, event: Dictionary) -> Array:
	var completed: Array = []
	var defs := Db.quests()
	for id in defs:
		var def: Dictionary = defs[id]
		var st := state(save, str(id))
		if st.done or not _open(save, def):
			continue
		var goal: Dictionary = def.get("goal", {})
		var target := _target(goal)
		var prog: int = st.progress
		match str(goal.get("type", "")):
			"clear_stage":
				var stage := str(goal.get("stage", ""))
				if save.progress.cleared.has(stage) \
						or (event.get("type") == "clear" and str(event.get("stage", "")) == stage):
					prog = 1
			"clear_with_hero":
				if event.get("type") == "clear" and str(event.get("stage", "")) == str(goal.get("stage", "")) \
						and str(event.get("hero", "")) == str(goal.get("hero", "")):
					prog = 1
			"free_villagers":
				if event.get("type") == "villagers":
					prog += int(event.get("count", 0))
			"kill":
				if event.get("type") == "kills" and str(event.get("enemy", "")) == str(goal.get("enemy", "")):
					prog += int(event.get("count", 0))
			"stage_stars":
				prog = save.progress.star_count(str(goal.get("stage", "")))
			"world_stars":
				prog = save.progress.world_stars(int(goal.get("world", 1)))
		prog = mini(prog, target)
		var done := prog >= target
		if prog != st.progress or done:
			save.quests[str(id)] = {"progress": prog, "done": done, "claimed": false}
		if done:
			completed.append(str(id))
	return completed


## Quests to show: claimable first, then in progress; mains before sides. Claimed and
## locked ones are hidden. Each entry is the quest def plus progress/done/claimed.
static func visible(save: SaveGame) -> Array:
	var buckets: Array = [[], [], [], []]  # claimable main, claimable side, main, side
	var defs := Db.quests()
	for id in defs:
		var def: Dictionary = defs[id]
		var st := state(save, str(id))
		if st.claimed or not _open(save, def):
			continue
		var entry: Dictionary = def.duplicate(true)
		entry.merge(st, true)
		var side := 1 if str(def.get("kind", "side")) == "side" else 0
		buckets[(0 if st.done else 2) + side].append(entry)
	var out: Array = []
	for b in buckets:
		out.append_array(b)
	return out


## Pays a finished, unclaimed quest. Returns {id, coins, crystals, xp, item, item_coins,
## unlocked_done (ids of quests that became done because this claim opened them)}
## or {} when it can't be claimed. A full stash turns the item into coins.
static func claim(save: SaveGame, id: String, rng: RandomNumberGenerator) -> Dictionary:
	var def: Dictionary = Db.quests().get(id, {})
	var st := state(save, id)
	if def.is_empty() or not st.done or st.claimed:
		return {}
	var rw: Dictionary = def.get("reward", {})
	var out := {"id": id, "coins": int(rw.get("coins", 0)), "crystals": int(rw.get("crystals", 0)),
			"xp": int(rw.get("xp", 0)), "item": null, "item_coins": 0, "unlocked_done": []}
	if out.xp > 0:
		var hero := save.roster.hero(save.active_hero)
		if hero != null:
			var res := XpCurve.add(hero.level, hero.xp, out.xp)
			hero.level = res.x
			hero.xp = res.y
	if rw.has("item_rarity"):
		var item := _roll_item(str(rw.item_rarity), save.active_hero, rng)
		if item != null:
			if save.stash.is_full():
				out.item_coins = Shop.sell_price(item)
			else:
				save.stash.add(item)
				out.item = item
	save.coins += out.coins + out.item_coins
	save.crystals += out.crystals
	save.quests[id] = {"progress": st.progress, "done": true, "claimed": true}
	# Unlocked quests pick up work already done; the ids are for the UI.
	out["unlocked_done"] = refresh(save)
	return out


## A piece of gear for the hero at exactly the given rarity, at stage 1-B's item level.
static func _roll_item(rarity: String, hero_id: String, rng: RandomNumberGenerator) -> Item:
	var bases := Db.item_bases()
	var pool: Array = []
	for bid in bases:
		if hero_id in bases[bid].get("heroes", []):
			pool.append(str(bid))
	if pool.is_empty():
		return null
	pool.sort()
	var roller := LootRoller.new(rng)
	var level := int(REWARD_ITEM_LEVEL)
	return roller.make_item(pool[rng.randi_range(0, pool.size() - 1)], int(RARITY.get(rarity, 1)), level)
