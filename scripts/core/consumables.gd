class_name Consumables
extends RefCounted
## Quick-slot consumables (data/consumables.json): bought from Tao for gold, carried up to
## CARRY_LIMIT of each, used from a quick slot in a level. Pure and static over a SaveGame
## (`save.consumables` = {id: count}, `save.quick` = {hero: [ids per slot]}).
## Entries with `hidden` (lantern oil, until the Spirit Lantern exists) are not sold.

const CARRY_LIMIT := 5


static func def(id: String) -> Dictionary:
	var d: Variant = Db.consumables().get(id)
	return d if d is Dictionary else {}


## What Tao sells: every entry that isn't hidden, in data order.
static func stock() -> Array:
	var out: Array = []
	for id in Db.consumables():
		var d := def(str(id))
		if not bool(d.get("hidden", false)):
			out.append(d)
	return out


static func count(save: SaveGame, id: String) -> int:
	return int(save.consumables.get(id, 0))


## Cost of `n` of `id` (each entry's cost times n).
static func cost_of(id: String, n: int) -> Dictionary:
	var out := {}
	var c: Variant = def(id).get("cost", {})
	if c is Dictionary:
		for k in c:
			out[k] = int(c[k]) * n
	return out


static func can_buy(save: SaveGame, id: String, n := 1) -> bool:
	var d := def(id)
	if d.is_empty() or bool(d.get("hidden", false)) or n <= 0:
		return false
	if count(save, id) + n > CARRY_LIMIT:
		return false
	return save.wallet.can_afford(cost_of(id, n))


## Buys `n` at once, or none when it would pass the carry limit or the gold is short.
static func buy(save: SaveGame, id: String, n := 1) -> bool:
	if not can_buy(save, id, n):
		return false
	if not save.wallet.pay(cost_of(id, n)):
		return false
	save.consumables[id] = count(save, id) + n
	return true


## Uses one: false when none are carried.
static func use(save: SaveGame, id: String) -> bool:
	var n := count(save, id)
	if n <= 0:
		return false
	if n == 1:
		save.consumables.erase(id)
	else:
		save.consumables[id] = n - 1
	return true


## Puts `id` in the hero's quick slot `slot` ("" empties it). False for a slot the hero doesn't
## have yet or an unknown item.
static func assign_quick(save: SaveGame, hero: String, slot: int, id: String) -> bool:
	var slots := Upgrades.quick_slots(save)
	if slot < 0 or slot >= slots or not Db.HERO_IDS.has(hero):
		return false
	if id != "" and def(id).is_empty():
		return false
	var list: Array = []
	var cur: Variant = save.quick.get(hero, [])
	if cur is Array:
		list = (cur as Array).duplicate()
	while list.size() < slots:
		list.append("")
	if id != "":
		# One item lives in one slot: moving it empties the slot it was in.
		for i in list.size():
			if str(list[i]) == id:
				list[i] = ""
	list[slot] = id
	save.quick[hero] = list
	return true
