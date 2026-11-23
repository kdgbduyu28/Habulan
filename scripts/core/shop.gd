class_name Shop
extends RefCounted
## Selling spare gear for coins. Buying lives in Tao.

const RARITY_MULT := [1, 3, 8, 20]


static func sell_price(item: Item) -> int:
	return (5 + 2 * item.item_level) * RARITY_MULT[item.rarity]


## Sells an unequipped stash item. Returns the coins gained (0 if refused).
static func sell(save: SaveGame, uid: String) -> int:
	if save.roster.wearer_of(uid) != "":
		return 0
	var item := save.stash.take(uid)
	if item == null:
		return 0
	var price := sell_price(item)
	save.coins += price
	return price
