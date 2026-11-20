class_name RunLedger
extends RefCounted
## What a hero has gained during one dungeon run, settled once when the run ends.
##   clear / retreat: keep XP, gold and items (items that don't fit are sold).
##   death:           keep XP and gold, lose the items picked up this run.

var class_id := ""
var dungeon_id := ""
var xp := 0
var gold := 0
var items: Array = [] # of Item
var elapsed := 0.0
var resolved := false


func _init(p_class_id: String = "", p_dungeon_id: String = "") -> void:
	class_id = p_class_id
	dungeon_id = p_dungeon_id


func resolve(outcome: String, save: SaveGame) -> Dictionary:
	if resolved:
		return {}
	resolved = true
	var hero := save.roster.hero(class_id)
	var result := {
		"outcome": outcome, "dungeon_id": dungeon_id, "class_id": class_id, "time": elapsed,
		"xp": xp, "gold": gold, "kept": [], "lost": [], "auto_sold": [], "auto_sold_gold": 0,
		"level_ups": 0, "first_clear": false,
	}
	if hero != null:
		var before := hero.level
		var v := XpCurve.add(hero.level, hero.xp, xp)
		hero.level = v.x
		hero.xp = v.y
		result.level_ups = hero.level - before
	save.gold += gold

	if outcome == "death":
		result.lost = items.duplicate()
	else:
		for it in items:
			if save.stash.add(it):
				result.kept.append(it)
			else:
				var price := Shop.sell_price(it)
				result.auto_sold.append(it)
				result.auto_sold_gold += price
				save.gold += price

	if outcome == "clear" and hero != null:
		result.first_clear = not hero.clears.has(dungeon_id)
		var rec: Dictionary = hero.clears.get(dungeon_id, {"best_time": elapsed, "count": 0})
		rec.best_time = minf(float(rec.best_time), elapsed) if rec.count > 0 else elapsed
		rec.count = int(rec.count) + 1
		hero.clears[dungeon_id] = rec
		var boss: String = Db.dungeon(dungeon_id).get("boss", "")
		if boss != "":
			save.bosses_beaten[boss] = true

	save.active_run = {}
	save.last_entrance = dungeon_id
	return result


func to_dict() -> Dictionary:
	var arr: Array = []
	for it in items:
		arr.append(it.to_dict())
	return {"class_id": class_id, "dungeon_id": dungeon_id, "xp": xp, "gold": gold,
		"items": arr, "elapsed": elapsed}


static func from_dict(d: Dictionary) -> RunLedger:
	var r := RunLedger.new(str(d.get("class_id", "")), str(d.get("dungeon_id", "")))
	r.xp = maxi(0, int(d.get("xp", 0)))
	r.gold = maxi(0, int(d.get("gold", 0)))
	r.elapsed = float(d.get("elapsed", 0.0))
	for raw in d.get("items", []):
		if raw is Dictionary:
			r.items.append(Item.from_dict(raw))
	return r
