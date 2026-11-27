class_name Upgrades
extends RefCounted
## Misteryosong Tao's fixed upgrades (data/upgrades.json). Pure and static: every call reads or
## changes a SaveGame. Each upgrade is bought once; there is no random loot and no rarity.
##
## An entry's `effect` is {"mul": {stat: factor}, "add": {stat: amount}}. Kit stats are keys of
## heroes.json `kit_stats`; the others are `spell_cost` (every Teks spell cost), `focus_max`,
## `charm_slots` and `quick_slots`. An entry applies to its own hero, or to every hero when
## `hero` is "shared" or `shared_effect` is set (the charm pouch is sold under Teks).

const BASE_QUICK_SLOTS := 1


## World `w`'s stock is on sale once the boss of world w-1 is beaten. World 1 always is.
static func world_unlocked(save: SaveGame, w: int) -> bool:
	return w <= 1 or save.cleared.has("%d-B" % (w - 1))


## Every upgrade of worlds 1..`world` in shop order (owned ones included; the panel marks them).
static func stock(_save: SaveGame, world: int) -> Array:
	var out: Array = []
	for e in Db.upgrades():
		if e is Dictionary and int((e as Dictionary).get("world", 1)) <= world:
			out.append(e)
	return out


static func owned(save: SaveGame, id: String) -> bool:
	return save.upgrades.has(id)


## Not owned yet, its world is unlocked, and the wallet covers the whole cost.
static func can_buy(save: SaveGame, id: String) -> bool:
	var e := Db.upgrade(id)
	if e.is_empty() or owned(save, id):
		return false
	if not world_unlocked(save, int(e.get("world", 1))):
		return false
	return save.wallet.can_afford(_cost(e))


## Pays and marks it owned. False (nothing changes) when can_buy is false.
static func buy(save: SaveGame, id: String) -> bool:
	if not can_buy(save, id):
		return false
	var e := Db.upgrade(id)
	if not save.wallet.pay(_cost(e)):
		return false
	save.upgrades[id] = true
	QuestBook.record_event(save, {"type": "buy_upgrade", "id": id})
	return true


## True when the upgrade's effect reaches `hero_id`.
static func applies_to(e: Dictionary, hero_id: String) -> bool:
	var h := str(e.get("hero", ""))
	return h == hero_id or h == "shared" or bool(e.get("shared_effect", false))


## The owned upgrades' effects for one hero, merged: {"mul": {stat: product}, "add": {stat: sum}}.
static func effects_for(save: SaveGame, hero_id: String) -> Dictionary:
	var out := {"mul": {}, "add": {}}
	for e in Db.upgrades():
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		if owned(save, str(d.get("id", ""))) and applies_to(d, hero_id):
			merge_effect(out, d.get("effect", {}))
	return out


## Merges one {"mul", "add"} effect into `into` (multipliers multiply, adds add).
static func merge_effect(into: Dictionary, effect: Variant) -> void:
	if not effect is Dictionary:
		return
	var mul: Variant = (effect as Dictionary).get("mul", {})
	if mul is Dictionary:
		for k in mul:
			into.mul[k] = float(into.mul.get(k, 1.0)) * float(mul[k])
	var add: Variant = (effect as Dictionary).get("add", {})
	if add is Dictionary:
		for k in add:
			into.add[k] = float(into.add.get(k, 0.0)) + float(add[k])


## Sum of an `add` stat over every owned upgrade, whoever it is sold under (slot counts).
static func global_add(save: SaveGame, key: String) -> float:
	var total := 0.0
	for e in Db.upgrades():
		if e is Dictionary and owned(save, str((e as Dictionary).get("id", ""))):
			var add: Variant = ((e as Dictionary).get("effect", {}) as Dictionary).get("add", {})
			if add is Dictionary:
				total += float((add as Dictionary).get(key, 0.0))
	return total


## Quick item slots: 1, plus Tao's extra quick slot.
static func quick_slots(save: SaveGame) -> int:
	return BASE_QUICK_SLOTS + int(global_add(save, "quick_slots"))


## The highest world whose stock is on sale.
static func open_world(save: SaveGame) -> int:
	var w := 1
	while w < 6 and world_unlocked(save, w + 1):
		w += 1
	return w


## Red dot on Tao: some upgrade or charm not owned yet is affordable right now.
static func has_dot(save: SaveGame) -> bool:
	for e in stock(save, open_world(save)):
		if can_buy(save, str((e as Dictionary).get("id", ""))):
			return true
	for id in Db.charms():
		if Charms.can_buy(save, str(id)):
			return true
	return false


static func _cost(e: Dictionary) -> Dictionary:
	var c: Variant = e.get("cost", {})
	return c if c is Dictionary else {}
