class_name SixNights
extends RefCounted
## After the ending: all six bosses in one go, on one set of hearts, against the clock. A run lives
## in Game.nights while it lasts; each boss is its ordinary level, which asks the run what to do when
## the boss or the hero goes down. The save keeps each hero's best time (level_stats["nights:<hero>"]).
## The only rest is the shrine before each boss. Nothing can be retried, and dawn trials don't count.

const LEVELS: PackedStringArray = ["1-B", "2-B", "3-B", "4-B", "5-B", "6-B"]
const LAST := "6-B"
const PRIZE := "six_nights_charm"
const GOLD_FIRST := 500
const GOLD_BEST := 150

var hero_id := "totoy"
## Bosses beaten so far; also the index of the one being fought.
var night := 0
var time := 0.0
## Hearts carried into the next night (quarters; 0 = full, for the first).
var quarters := 0


static func make(p_hero: String) -> SixNights:
	var n := SixNights.new()
	n.hero_id = p_hero
	return n


static func is_known(save: SaveGame) -> bool:
	return save != null and save.cleared.has(LAST)


static func key(hero: String) -> String:
	return "nights:" + hero


## The hero's best time, or -1.
static func best(save: SaveGame, hero: String) -> float:
	return float((save.level_stats.get(key(hero), {}) as Dictionary).get("best_time", -1.0))


func level_id() -> String:
	return LEVELS[mini(night, LEVELS.size() - 1)]


func is_won() -> bool:
	return night >= LEVELS.size()


## A boss is down after `seconds`, with `left` quarters of heart still there.
func beat(seconds: float, left: int) -> void:
	time += seconds
	quarters = maxi(1, left)
	night += 1


## Ends the run in the save. Returns {won, night, time, best, new_best, gold, prize}.
func settle(save: SaveGame) -> Dictionary:
	var before := best(save, hero_id)
	var out := {"won": is_won(), "night": night, "time": time, "best": before, "new_best": false, "gold": 0, "prize": false}
	var st: Dictionary = (save.level_stats.get(key(hero_id), {}) as Dictionary).duplicate(true)
	st["attempts"] = int(st.get("attempts", 0)) + 1
	if is_won():
		st["clears"] = int(st.get("clears", 0)) + 1
		out.new_best = before < 0.0 or time < before
		if out.new_best:
			st["best_time"] = time
			out.best = time
			out.gold = GOLD_FIRST if before < 0.0 else GOLD_BEST
			save.wallet.add("gold", out.gold)
		if not Charms.owned(save, PRIZE):
			Charms.give(save, PRIZE)
			out.prize = true
	save.level_stats[key(hero_id)] = st
	return out
