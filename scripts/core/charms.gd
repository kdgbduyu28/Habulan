class_name Charms
extends RefCounted
## Charms (data/charms.json): bought once from Tao, then equipped per hero in charm slots. Pure
## and static over a SaveGame (`save.charms` = {"owned": {id: true}, "equipped": {hero: [ids]}}).
## One owned charm can be worn by every hero; only one hero plays at a time.

const BASE_SLOTS := 1


## Charm slots per hero: 1, plus the expanded charm pouch.
static func slots(save: SaveGame) -> int:
	return BASE_SLOTS + int(Upgrades.global_add(save, "charm_slots")) + (1 if save.upgrades.has("root_sigil") else 0)


static func owned(save: SaveGame, id: String) -> bool:
	return (save.charms.get("owned", {}) as Dictionary).has(id)


static func can_buy(save: SaveGame, id: String) -> bool:
	var c: Variant = Db.charms().get(id)
	if not c is Dictionary or owned(save, id) or bool((c as Dictionary).get("prize", false)):
		return false
	if not Upgrades.world_unlocked(save, int((c as Dictionary).get("world", 1))):
		return false
	var cost: Variant = (c as Dictionary).get("cost", {})
	return save.wallet.can_afford(cost if cost is Dictionary else {})


static func buy(save: SaveGame, id: String) -> bool:
	if not can_buy(save, id):
		return false
	var cost: Variant = (Db.charms()[id] as Dictionary).get("cost", {})
	if not save.wallet.pay(cost if cost is Dictionary else {}):
		return false
	_owned_map(save)[id] = true
	return true


## A charm that is won, not bought (`prize` in the data: Tao doesn't list it).
static func give(save: SaveGame, id: String) -> void:
	_owned_map(save)[id] = true


## The hero's equipped charms (owned ones only, at most slots()).
static func equipped(save: SaveGame, hero: String) -> Array:
	var out: Array = []
	var list: Variant = (save.charms.get("equipped", {}) as Dictionary).get(hero, [])
	if list is Array:
		for id in (list as Array):
			if owned(save, str(id)) and not out.has(str(id)):
				out.append(str(id))
	while out.size() > slots(save):
		out.pop_front()
	return out


## Equips an owned charm. When the slots are full, the oldest one comes off.
static func equip(save: SaveGame, hero: String, id: String) -> bool:
	if not owned(save, id) or not Db.HERO_IDS.has(hero):
		return false
	var list := equipped(save, hero)
	if list.has(id):
		return true
	list.append(id)
	while list.size() > slots(save):
		list.pop_front()
	_equipped_map(save)[hero] = list
	return true


static func unequip(save: SaveGame, hero: String, id: String) -> void:
	var list := equipped(save, hero)
	list.erase(id)
	_equipped_map(save)[hero] = list


## The equipped charms' effects for a hero, merged like Upgrades.effects_for.
static func effects_for(save: SaveGame, hero: String) -> Dictionary:
	var out := {"mul": {}, "add": {}}
	for id in equipped(save, hero):
		var c: Variant = Db.charms().get(id)
		if c is Dictionary:
			Upgrades.merge_effect(out, (c as Dictionary).get("effect", {}))
	return out


static func _owned_map(save: SaveGame) -> Dictionary:
	if not save.charms.get("owned") is Dictionary:
		save.charms["owned"] = {}
	return save.charms["owned"]


static func _equipped_map(save: SaveGame) -> Dictionary:
	if not save.charms.get("equipped") is Dictionary:
		save.charms["equipped"] = {}
	return save.charms["equipped"]
