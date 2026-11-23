class_name Roster
extends RefCounted
## All three heroes in one save. Gear lives in the shared Stash; heroes hold item uids.

const HERO_IDS := ["totoy", "nene", "teks"]

var heroes := {} # hero id -> HeroState


func _init() -> void:
	for id in HERO_IDS:
		heroes[id] = HeroState.new(id)


func hero(hero_id: String) -> HeroState:
	return heroes.get(hero_id)


## Puts an item from the stash on a hero. Wrong class or unknown item -> false.
## A shared item already worn by another hero moves over (their slot empties).
func equip(hero_id: String, uid: String, stash: Stash) -> bool:
	var h := hero(hero_id)
	var item := stash.get_item(uid)
	if h == null or item == null or not item.can_equip(hero_id):
		return false
	var slot := item.slot()
	if not slot in HeroState.SLOTS:
		return false
	var wearer := wearer_of(uid)
	if wearer != "" and wearer != hero_id:
		unequip(wearer, slot)
	h.equipped[slot] = uid
	return true


func unequip(hero_id: String, slot: String) -> void:
	var h := hero(hero_id)
	if h != null and h.equipped.has(slot):
		h.equipped[slot] = ""


func wearer_of(uid: String) -> String:
	if uid == "":
		return ""
	for id in HERO_IDS:
		if uid in heroes[id].equipped.values():
			return id
	return ""


## Clears equipped uids that no longer exist in the stash (e.g. after a bad save).
func drop_missing(stash: Stash) -> void:
	for id in HERO_IDS:
		for slot in HeroState.SLOTS:
			var uid: String = heroes[id].equipped[slot]
			if uid != "" and stash.get_item(uid) == null:
				heroes[id].equipped[slot] = ""


func to_dict() -> Dictionary:
	var d := {}
	for id in HERO_IDS:
		d[id] = heroes[id].to_dict()
	return d


static func from_dict(d: Dictionary) -> Roster:
	var r := Roster.new()
	for id in HERO_IDS:
		if d.get(id) is Dictionary:
			var h := HeroState.from_dict(d[id])
			h.hero_id = id
			r.heroes[id] = h
	return r
