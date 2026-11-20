class_name Roster
extends RefCounted
## All three heroes in one save. Gear lives in the shared Stash; heroes hold item uids.

const CLASS_IDS := ["barbarian", "mage", "archer"]

var heroes := {} # class id -> HeroState


func _init() -> void:
	for c in CLASS_IDS:
		heroes[c] = HeroState.new(c)


func hero(class_id: String) -> HeroState:
	return heroes.get(class_id)


## Puts an item from the stash on a hero. Wrong class or unknown item -> false.
## A shared item already worn by another hero moves over (their slot empties).
func equip(class_id: String, uid: String, stash: Stash) -> bool:
	var h := hero(class_id)
	var item := stash.get_item(uid)
	if h == null or item == null or not item.can_equip(class_id):
		return false
	var slot := item.slot()
	if not slot in HeroState.SLOTS:
		return false
	var wearer := wearer_of(uid)
	if wearer != "" and wearer != class_id:
		unequip(wearer, slot)
	h.equipped[slot] = uid
	return true


func unequip(class_id: String, slot: String) -> void:
	var h := hero(class_id)
	if h != null and h.equipped.has(slot):
		h.equipped[slot] = ""


func wearer_of(uid: String) -> String:
	if uid == "":
		return ""
	for c in CLASS_IDS:
		if uid in heroes[c].equipped.values():
			return c
	return ""


## Clears equipped uids that no longer exist in the stash (e.g. after a bad save).
func drop_missing(stash: Stash) -> void:
	for c in CLASS_IDS:
		for s in HeroState.SLOTS:
			var uid: String = heroes[c].equipped[s]
			if uid != "" and stash.get_item(uid) == null:
				heroes[c].equipped[s] = ""


func to_dict() -> Dictionary:
	var d := {}
	for c in CLASS_IDS:
		d[c] = heroes[c].to_dict()
	return d


static func from_dict(d: Dictionary) -> Roster:
	var r := Roster.new()
	for c in CLASS_IDS:
		if d.get(c) is Dictionary:
			var h := HeroState.from_dict(d[c])
			h.class_id = c
			r.heroes[c] = h
	return r
