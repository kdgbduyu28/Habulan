class_name Skills
extends RefCounted
## The skill tree (data/skills.json): three branches of four skills for each hero. Every level
## after the first gives each hero one point to spend on their own tree. A branch is learned from
## the top down, and its skills cost 1, 2, 3 and 4 points. Pure and static, like Upgrades.
##
## The save holds only what is learned; points are worked out from the level. So an old save has
## its points at once, and a reset (free, at camp) always gives every one of them back.


## The hero's branches: [{id, name, text, skills: [{id, name, text, cost, effect}]}].
static func branches(hero: String) -> Array:
	var v: Variant = Db.skills().get(hero, [])
	return v if v is Array else []


static func learned(save: SaveGame, hero: String, id: String) -> bool:
	return (save.skills.get(hero, {}) as Dictionary).has(id)


static func total_points(save: SaveGame) -> int:
	return maxi(0, save.profile.level - 1)


static func spent(save: SaveGame, hero: String) -> int:
	var n := 0
	for b: Dictionary in branches(hero):
		for s: Dictionary in b.skills:
			if learned(save, hero, str(s.id)):
				n += int(s.cost)
	return n


static func free_points(save: SaveGame, hero: String) -> int:
	return maxi(0, total_points(save) - spent(save, hero))


## Why a skill can't be learned now, in a player's words; "" when it can.
static func why_not(save: SaveGame, hero: String, id: String) -> String:
	for b: Dictionary in branches(hero):
		var before := {}
		for s: Dictionary in b.skills:
			if str(s.id) == id:
				if learned(save, hero, id):
					return "Learned"
				if not before.is_empty() and not learned(save, hero, str(before.id)):
					return "Learn %s first" % str(before.name)
				var short := int(s.cost) - free_points(save, hero)
				return "" if short <= 0 else "Needs %d more point%s" % [short, "" if short == 1 else "s"]
			before = s
	return "Unknown skill"


static func learn(save: SaveGame, hero: String, id: String) -> bool:
	if why_not(save, hero, id) != "":
		return false
	if not save.skills.has(hero):
		save.skills[hero] = {}
	save.skills[hero][id] = true
	return true


## Forgets one hero's skills; every point is free again. False when there was nothing to forget.
static func reset(save: SaveGame, hero: String) -> bool:
	if (save.skills.get(hero, {}) as Dictionary).is_empty():
		return false
	save.skills.erase(hero)
	return true


## The learned skills' effects, merged like Upgrades.effects_for.
static func effects_for(save: SaveGame, hero: String) -> Dictionary:
	var out := {"mul": {}, "add": {}}
	for b: Dictionary in branches(hero):
		for s: Dictionary in b.skills:
			if learned(save, hero, str(s.id)):
				Upgrades.merge_effect(out, s.get("effect", {}))
	return out


## Red dot on the menu: some hero can learn something right now.
static func has_dot(save: SaveGame) -> bool:
	for hero in Db.HERO_IDS:
		for b: Dictionary in branches(hero):
			for s: Dictionary in b.skills:
				if why_not(save, hero, str(s.id)) == "":
					return true
	return false
