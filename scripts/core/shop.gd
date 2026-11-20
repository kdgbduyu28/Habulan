class_name Shop
extends RefCounted
## Aling Nena's sari-sari store: sell gear, buy potion slots. No gambling, no boxes.

const POTION_PRICE := 0 # refills at the well are free
const MAX_POTION_SLOTS := 6
const RARITY_MULT := [1, 3, 8, 20]


static func sell_price(item: Item) -> int:
	return (5 + 2 * item.item_level) * RARITY_MULT[item.rarity]


## Sells an unequipped stash item. Returns the gold gained (0 if refused).
static func sell(save: SaveGame, uid: String) -> int:
	if save.roster.wearer_of(uid) != "":
		return 0
	var item := save.stash.take(uid)
	if item == null:
		return 0
	var price := sell_price(item)
	save.gold += price
	return price


static func slot_upgrade_price(slots: int) -> int:
	return 200 * (slots - 2)


static func can_buy_potion_slot(save: SaveGame) -> bool:
	return save.potion_slots < MAX_POTION_SLOTS and save.gold >= slot_upgrade_price(save.potion_slots)


static func buy_potion_slot(save: SaveGame) -> bool:
	if not can_buy_potion_slot(save):
		return false
	save.gold -= slot_upgrade_price(save.potion_slots)
	save.potion_slots += 1
	save.potions += 1
	return true
