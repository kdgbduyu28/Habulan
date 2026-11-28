class_name QuestBook
extends RefCounted
## Ermitanyo's quests (data/quests.json). Pure and static over a SaveGame
## (`save.quests` = {id: {accepted, progress, done, claimed}}).
##
## Flow (bible §12): offered (its `requires` quest is done) -> accept (auto for main quests) ->
## journal -> progress -> done -> claim in the journal (return to Ermitanyo) -> reward.
## Goals: clear_level {level}, clear_as {level, hero, no_damage?}, find_extras {count},
## defeat {kind, count}, collect {kind, count} (gathered in levels, not spent) and
## buy_upgrade {count}, plus the in-level goals collect_item {item} and interact {target, count}.
## Dev-room results never count toward any quest.
##
## In-level quests (Plan 4): a quest with an `npc` key is offered only by that NPC inside a
## level (Level.talk_to accepts it), never by Ermitanyo's journal. Its collect_item / interact
## goals advance at once through record_event({type: "collect_item", item} or
## {type: "interact", target, count}), even before the quest is accepted, so an item found
## early still counts: accepting it then completes it at once.


static func def(id: String) -> Dictionary:
	var d: Variant = Db.quests().get(id)
	return d if d is Dictionary else {}


static func state(save: SaveGame, id: String) -> Dictionary:
	var out := {"accepted": false, "progress": 0, "done": false, "claimed": false}
	var s: Variant = save.quests.get(id, {})
	if s is Dictionary:
		for k in out:
			if (s as Dictionary).has(k):
				out[k] = int((s as Dictionary)[k]) if k == "progress" else bool((s as Dictionary)[k])
	return out


static func _store(save: SaveGame, id: String, st: Dictionary) -> void:
	save.quests[id] = st


## How many steps the goal needs (1 for level goals).
static func goal_count(id: String) -> int:
	var g: Variant = def(id).get("goal", {})
	if not g is Dictionary:
		return 1
	return maxi(1, int((g as Dictionary).get("count", 1)))


## Offered: its `requires` quest (if any) is done.
static func is_offered(save: SaveGame, id: String) -> bool:
	var d := def(id)
	if d.is_empty():
		return false
	var req := str(d.get("requires", ""))
	return req == "" or bool(state(save, req).done)


## Offered and not accepted yet (what Ermitanyo has to give).
static func available(save: SaveGame) -> Array:
	refresh(save)
	var out: Array = []
	for id in Db.quests():
		var st := state(save, str(id))
		if is_offered(save, str(id)) and not st.accepted and not is_npc_quest(str(id)):
			out.append(str(id))
	return out


## Offered only by an NPC inside a level (its `npc` key), not by Ermitanyo's journal.
static func is_npc_quest(id: String) -> bool:
	return str(def(id).get("npc", "")) != ""


static func accept(save: SaveGame, id: String) -> bool:
	if not is_offered(save, id):
		return false
	var st := state(save, id)
	if st.accepted:
		return false
	st.accepted = true
	_store(save, id, st)
	_check_now(save, id)
	return true


## Accepts every offered auto_accept quest (the main chain). Called by every mutating call and
## by Game on load.
static func refresh(save: SaveGame) -> void:
	var changed := true
	while changed:
		changed = false
		for id in Db.quests():
			var d := def(str(id))
			if bool(d.get("auto_accept", false)) and is_offered(save, str(id)) \
					and not state(save, str(id)).accepted:
				var st := state(save, str(id))
				st.accepted = true
				_store(save, str(id), st)
				_check_now(save, str(id))
				changed = true


## Goals that read the save's totals complete on accept if already met (find_extras).
static func _check_now(save: SaveGame, id: String) -> void:
	var g: Dictionary = def(id).get("goal", {})
	var type := str(g.get("type", ""))
	if type == "find_extras":
		_progress_to(save, id, _world_extras(save))
	elif type == "collect_item" or type == "interact":
		_progress_to(save, id, int(state(save, id).progress))


static func _world_extras(save: SaveGame) -> int:
	var n := 0
	for k in save.extras:
		var lvl := str(k).get_slice(":", 0)
		if not Db.DEV_LEVELS.has(lvl):
			n += 1
	return n


## Sets progress (never down) and marks done at the goal. True when it just completed.
static func _progress_to(save: SaveGame, id: String, value: int) -> bool:
	var st := state(save, id)
	if st.done or not st.accepted:
		return false
	st.progress = maxi(int(st.progress), mini(value, goal_count(id)))
	if int(st.progress) >= goal_count(id):
		st.done = true
	_store(save, id, st)
	return bool(st.done)


## A finished level run (call after result.apply(save), so extras are in the save). Returns
## the ids that just completed; the next main quest is then auto-accepted.
static func record(save: SaveGame, result: LevelResult) -> Array:
	refresh(save)
	var done: Array = []
	if Db.DEV_LEVELS.has(result.level_id):
		return done  # dev rooms never count toward any quest
	var clear := result.outcome == "clear"
	for qid in Db.quests():
		var id := str(qid)
		var st := state(save, id)
		if not st.accepted or st.done:
			continue
		var g: Dictionary = def(id).get("goal", {})
		var hit := false
		match str(g.get("type", "")):
			"clear_level":
				if clear and result.level_id == str(g.get("level", "")):
					hit = _progress_to(save, id, 1)
			"clear_as":
				if clear and result.level_id == str(g.get("level", "")) \
						and result.hero_id == str(g.get("hero", "")) \
						and (not bool(g.get("no_damage", false)) or result.damage_taken_q == 0):
					hit = _progress_to(save, id, 1)
			"find_extras":
				hit = _progress_to(save, id, _world_extras(save))
			"defeat":
				var k := int(result.kills.get(str(g.get("kind", "")), 0))
				if k > 0:
					hit = _progress_to(save, id, int(st.progress) + k)
			"collect":
				var kind := str(g.get("kind", ""))
				var n := result.gold if kind == "gold" else int(result.mats.get(kind, 0))
				if n > 0:
					hit = _progress_to(save, id, int(st.progress) + n)
		if hit:
			done.append(id)
	refresh(save)
	return done


## Events outside the level result: {"type": "buy_upgrade"} (Upgrades.buy sends it), and the
## in-level {"type": "collect_item", "item"} and {"type": "interact", "target", "count"?}
## (Level sends them as they happen). Returns completed ids. The in-level events also count
## for quests not accepted yet (progress kept for when they are).
static func record_event(save: SaveGame, ev: Dictionary) -> Array:
	refresh(save)
	var done: Array = []
	var type := str(ev.get("type", ""))
	for qid in Db.quests():
		var id := str(qid)
		var st := state(save, id)
		if st.done:
			continue
		var g: Dictionary = def(id).get("goal", {})
		var gtype := str(g.get("type", ""))
		if type != gtype:
			continue
		var n := 0
		match type:
			"buy_upgrade":
				n = 1 if st.accepted else 0
			"collect_item":
				n = 1 if str(g.get("item", "")) == str(ev.get("item", "")) else 0
			"interact":
				if str(g.get("target", "")) == str(ev.get("target", "")):
					n = maxi(1, int(ev.get("count", 1)))
		if n <= 0:
			continue
		if st.accepted:
			if _progress_to(save, id, int(st.progress) + n):
				done.append(id)
		else:
			st.progress = mini(int(st.progress) + n, goal_count(id))
			_store(save, id, st)
	refresh(save)
	return done


## Pays a done, unclaimed quest's reward once: gold and materials to the wallet, xp to the
## profile, a charm to the owned charms. Returns the reward (+ levels_gained), or {}.
static func claim(save: SaveGame, id: String) -> Dictionary:
	var st := state(save, id)
	if not st.done or st.claimed:
		return {}
	st.claimed = true
	_store(save, id, st)
	var reward: Dictionary = (def(id).get("reward", {}) as Dictionary).duplicate()
	var gained := 0
	for k in reward:
		var key := str(k)
		if key == "xp":
			gained += save.profile.add_xp(int(reward[k]))
		elif key == "charm":
			var owned: Variant = save.charms.get("owned")
			if not owned is Dictionary:
				save.charms["owned"] = {}
			save.charms.owned[str(reward[k])] = true
		elif Wallet.is_kind(key):
			save.wallet.add(key, int(reward[k]))
	reward["levels_gained"] = gained
	refresh(save)
	return reward


## Red dot on Ermitanyo: a quest can be claimed or accepted.
static func has_dot(save: SaveGame) -> bool:
	for qid in Db.quests():
		var st := state(save, str(qid))
		if st.done and not st.claimed and not is_npc_quest(str(qid)):
			return true
	return not available(save).is_empty()


## Accepted quests, for the journal: [{id, title, text, kind, progress, count, done, claimed}].
static func journal(save: SaveGame) -> Array:
	refresh(save)
	var out: Array = []
	for qid in Db.quests():
		var id := str(qid)
		var st := state(save, id)
		if not st.accepted:
			continue
		var d := def(id)
		out.append({"id": id, "title": str(d.get("title", id)), "text": str(d.get("text", "")),
				"kind": str(d.get("kind", "")), "progress": int(st.progress),
				"count": goal_count(id), "done": bool(st.done), "claimed": bool(st.claimed),
				"reward": d.get("reward", {})})
	return out


## The journal's bestiary: an entry per kind killed at least once, in enemies.json order:
## [{kind, name, kills, lore}].
static func bestiary(save: SaveGame) -> Array:
	var out: Array = []
	for kind in Db.enemies():
		var n := int(save.bestiary.get(str(kind), 0))
		if n <= 0:
			continue
		var e := Db.enemy(str(kind))
		out.append({"kind": str(kind), "name": str(e.get("name", kind)), "kills": n,
				"lore": str(e.get("lore", ""))})
	return out


## Folklore pages found so far, in data order: [{id, title, text}].
static func folklore_pages(save: SaveGame) -> Array:
	var out: Array = []
	for id in Db.folklore():
		if save.folklore.has(str(id)):
			out.append(Db.folklore()[id])
	return out
