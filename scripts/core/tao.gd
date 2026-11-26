class_name Tao
extends RefCounted
## Misteryosong Tao's shop: fixed stock from data/shop.json, unlimited copies, paid in
## coins or crystals. Later worlds' stock appears once that world is open and reached.


## The highest world that is open and whose first stage is unlocked (0 if none).
static func highest_world(save: SaveGame) -> int:
	var best := 0
	for key in Db.worlds():
		var n := int(key)
		var ids := Db.world_node_ids(n)
		if bool(Db.world(n).get("open", false)) and not ids.is_empty() \
				and save.progress.is_unlocked(ids[0]):
			best = maxi(best, n)
	return best


## Entries on sale. `entries` overrides data/shop.json (for tests).
static func stock(save: SaveGame, entries: Array = []) -> Array:
	var src: Array = entries if not entries.is_empty() else Db.shop_entries()
	var top := highest_world(save)
	var out: Array = []
	for e in src:
		if int(e.get("world", 1)) <= top:
			out.append(e)
	return out


static func entry(save: SaveGame, entry_id: String) -> Dictionary:
	for e in stock(save):
		if str(e.get("id", "")) == entry_id:
			return e
	return {}


static func can_buy(save: SaveGame, entry_id: String) -> bool:
	var e := entry(save, entry_id)
	if e.is_empty() or save.stash.is_full():
		return false
	return _balance(save, str(e.get("currency", "coins"))) >= int(e.get("price", 0))


## Buys one copy into the stash. Null (and nothing spent) if unaffordable or the stash is full.
static func buy(save: SaveGame, entry_id: String, rng: RandomNumberGenerator = null) -> Item:
	if not can_buy(save, entry_id):
		return null
	var e := entry(save, entry_id)
	var item := LootRoller.new(rng).make_item(str(e.base), int(e.get("rarity", 0)), int(e.get("item_level", 1)))
	if not save.stash.add(item):
		return null
	if str(e.get("currency", "coins")) == "crystals":
		save.crystals -= int(e.price)
	else:
		save.coins -= int(e.price)
	return item


static func _balance(save: SaveGame, currency: String) -> int:
	return save.crystals if currency == "crystals" else save.coins
