class_name LevelResult
extends RefCounted
## What one level run produced. The Level fills it as things happen; Game.finish_level()
## calls apply(save) once at the end ("clear" or "quit"). A checkpoint resume record keeps it
## mid-run ("in_progress") through to_dict() / from_dict().
##
## Quitting keeps every find (gold, materials, extras, secrets, kills); only a clear marks the
## level cleared and gives the clear XP. The dev rooms never count as World 1 progress.

const CLEAR_XP_FIRST := 40
const CLEAR_XP_REPLAY := 10
const EXTRA_XP := 25
const SECRET_XP := 15
const NEST_XP := 30
const BOSS_XP := 80
## Clearing this level always grants this key item (belt and braces against a soft-lock: 1-D's and
## 2-D's entry gates need them even if the run somehow skipped the pickup).
const CLEAR_GRANTS := {"1-4": "shrine_key", "2-4": "workshop_key"}

var level_id := ""
var hero_id := ""
## "clear" | "quit" | "in_progress"
var outcome := "in_progress"
var time := 0.0
var deaths := 0
var damage_taken_q := 0
var gold := 0
## Material -> amount picked up.
var mats := {}
## XP earned inside the level (kills, nest, boss). Clear / extra / secret XP is added by apply().
var xp := 0
## Marker ids of hero extras collected this run.
var extras := PackedStringArray()
## Marker id -> the extra's reward contents (gold / materials / heart_piece), paid once ever.
var extra_rewards := {}
## Marker ids of secrets found this run.
var secrets := PackedStringArray()
## Folklore page ids picked up this run.
var folklore := PackedStringArray()
var heart_pieces := 0
var containers := 0
## Enemy kind -> kills.
var kills := {}
## Consumable id -> uses.
var consumables_used := {}
## Marker ids already collected (chests, pickups, extras), so a resumed level skips them.
var taken := PackedStringArray()
## One-time markers used up this run (opened chests, taken heart / folklore markers); apply()
## writes them to save.opened so a replay doesn't give them again.
var opened := PackedStringArray()
## Quest items picked up this run (`quest_item` markers, a chest's `item`), by item id.
var quest_items := PackedStringArray()
## In-level interactions by target (a disarmed `trap` counts under its `target`, "trap").
var interacts := {}
## World flags set this run (a switch's `sets_flag`): written to save.flags on any outcome.
var flags := {}
## Key items picked up this run (`key_item` markers: shrine_key, spirit_lantern): save.upgrades.
var key_items := PackedStringArray()


static func make(p_level_id: String, p_hero_id: String) -> LevelResult:
	var r := LevelResult.new()
	r.level_id = p_level_id
	r.hero_id = p_hero_id
	return r


## The save key of a level's marker (extras, secrets): "<level>:<marker>".
static func marker_key(p_level_id: String, marker_id: String) -> String:
	return "%s:%s" % [p_level_id, marker_id]


## An enemy's drops from its enemies.json entry: `gold: [min, max]` rolled with `rng`, each
## `drop: {material: chance}` gives 1 with that chance, and `loot: {kind: n}` always drops.
## Returns {kind: n} with only positive entries.
static func roll_drops(def: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var g: Variant = def.get("gold", [])
	if g is Array and (g as Array).size() == 2:
		var lo := int((g as Array)[0])
		var hi := maxi(lo, int((g as Array)[1]))
		var n := rng.randi_range(lo, hi) if rng != null else lo
		if n > 0:
			out["gold"] = n
	var drop: Variant = def.get("drop", {})
	if drop is Dictionary:
		for k in drop:
			var chance := float(drop[k])
			if chance >= 1.0 or (chance > 0.0 and rng != null and rng.randf() < chance):
				out[str(k)] = int(out.get(str(k), 0)) + 1
	var loot: Variant = def.get("loot", {})
	if loot is Dictionary:
		for k in loot:
			var n := int(loot[k])
			if n > 0:
				out[str(k)] = int(out.get(str(k), 0)) + n
	return out


## The save.opened key of a one-time marker: "<level>/<marker>".
static func opened_key(p_level_id: String, marker_id: String) -> String:
	return "%s/%s" % [p_level_id, marker_id]


func add_opened(marker_id: String) -> void:
	if marker_id != "" and not opened.has(marker_id):
		opened.append(marker_id)


## Adds a find: "gold", a material, "heart_piece" or "heart_container".
func add_find(kind: String, n := 1) -> void:
	if n <= 0:
		return
	match kind:
		"gold":
			gold += n
		"heart_piece":
			heart_pieces += n
		"heart_container":
			containers += n
		_:
			if Wallet.MATERIALS.has(kind):
				mats[kind] = int(mats.get(kind, 0)) + n
			else:
				push_warning("LevelResult: unknown find '%s'" % kind)


## Adds every entry of a `contents` dictionary ({gold?, wood?, ..., heart_piece?: bool}).
func add_contents(contents: Dictionary) -> void:
	for k in contents:
		var v: Variant = contents[k]
		if v is bool:
			if v:
				add_find(str(k), 1)
		else:
			add_find(str(k), int(v))


func add_kill(kind: String, p_xp := 0) -> void:
	kills[kind] = int(kills.get(kind, 0)) + 1
	xp += maxi(0, p_xp)


func add_extra(marker_id: String, reward: Dictionary = {}) -> bool:
	if extras.has(marker_id):
		return false
	extras.append(marker_id)
	if not reward.is_empty():
		extra_rewards[marker_id] = reward.duplicate(true)
	return true


func add_secret(marker_id: String) -> void:
	if not secrets.has(marker_id):
		secrets.append(marker_id)


func add_folklore(page: String) -> void:
	if page != "" and not folklore.has(page):
		folklore.append(page)


func add_quest_item(item: String) -> void:
	if item != "" and not quest_items.has(item):
		quest_items.append(item)


func add_interact(target: String, n := 1) -> void:
	if target != "" and n > 0:
		interacts[target] = int(interacts.get(target, 0)) + n


func add_key_item(item: String) -> void:
	if item != "" and not key_items.has(item):
		key_items.append(item)


func set_flag(flag: String) -> void:
	if flag != "":
		flags[flag] = true


func mark_taken(marker_id: String) -> void:
	if marker_id != "" and not taken.has(marker_id):
		taken.append(marker_id)


func is_dev_room() -> bool:
	return Db.DEV_LEVELS.has(level_id)


## How many hero extras and secrets the level has: {"extras": n, "secrets": n}.
static func totals(layout: LevelLayout) -> Dictionary:
	var hidden := layout.markers_of("secret").size()
	for type in ["chest", "folklore", "heart", "key_item"]:
		for m in layout.markers_of(type):
			hidden += int(bool((m as Dictionary).get("secret", false)))
	return {"extras": layout.markers_of("extra").size(), "secrets": hidden}


## Applies the run to the save and returns its summary: {xp, levels_gained, first_clear, gold,
## mats, outcome, hero_id, time, extras, secrets, before, after}. `extras` and `secrets` are
## this run's marker ids; `before` and `after` are the profile's {level, xp} (the XP bar).
## Finds, kills (bestiary too) and level_stats always count; a clear marks the level cleared
## (never a dev room) and adds the clear XP. Extras and secrets found before pay nothing again.
func apply(save: SaveGame) -> Dictionary:
	var gain := xp
	var before := {"level": save.profile.level, "xp": save.profile.xp}
	var total_gold := gold
	var total_mats := mats.duplicate()
	save.wallet.add("gold", gold)
	for m in mats:
		save.wallet.add(str(m), int(mats[m]))
	for _i in heart_pieces:
		save.profile.add_heart_piece()
	for _i in containers:
		save.profile.add_container()
	for id in extras:
		var key := marker_key(level_id, id)
		if save.extras.has(key):
			continue
		save.extras[key] = true
		gain += EXTRA_XP
		var reward: Variant = extra_rewards.get(id, {})
		if reward is Dictionary:
			var r := LevelResult.new()
			r.add_contents(reward)
			save.wallet.add("gold", r.gold)
			total_gold += r.gold
			for m in r.mats:
				save.wallet.add(str(m), int(r.mats[m]))
				total_mats[m] = int(total_mats.get(m, 0)) + int(r.mats[m])
			for _i in r.heart_pieces:
				save.profile.add_heart_piece()
			for _i in r.containers:
				save.profile.add_container()
	for id in secrets:
		var key := marker_key(level_id, id)
		if not save.secrets.has(key):
			save.secrets[key] = true
			gain += SECRET_XP
	for page in folklore:
		save.folklore[page] = true
	for id in opened:
		save.opened[opened_key(level_id, id)] = true
	for f in flags:
		save.flags[str(f)] = true
	for k in key_items:
		save.upgrades[str(k)] = true
	for k in kills:
		save.bestiary[k] = int(save.bestiary.get(k, 0)) + int(kills[k])
	var first := false
	var grants := WorldPacks.dict("clear_grants", CLEAR_GRANTS)
	if outcome == "clear" and grants.has(level_id):
		save.upgrades[str(grants[level_id])] = true
	if outcome == "clear" and not is_dev_room():
		first = not save.cleared.has(level_id)
		save.cleared[level_id] = true
		gain += CLEAR_XP_FIRST if first else CLEAR_XP_REPLAY
	_record_stats(save)
	var gained := save.profile.add_xp(gain)
	return {"xp": gain, "levels_gained": gained, "first_clear": first, "gold": total_gold,
			"mats": total_mats, "outcome": outcome, "hero_id": hero_id, "time": time,
			"extras": Array(extras), "secrets": Array(secrets), "before": before,
			"after": {"level": save.profile.level, "xp": save.profile.xp}}


## Playtest numbers per level (the hidden stats screen).
func _record_stats(save: SaveGame) -> void:
	var st: Dictionary = save.level_stats.get(level_id, {})
	st["attempts"] = int(st.get("attempts", 0)) + 1
	st["deaths"] = int(st.get("deaths", 0)) + deaths
	st["time_total"] = float(st.get("time_total", 0.0)) + time
	if outcome == "clear":
		st["clears"] = int(st.get("clears", 0)) + 1
		var best := float(st.get("best_time", -1.0))
		if best < 0.0 or time < best:
			st["best_time"] = time
	else:
		st["clears"] = int(st.get("clears", 0))
	var heroes: Dictionary = st.get("heroes", {})
	heroes[hero_id] = int(heroes.get(hero_id, 0)) + 1
	st["heroes"] = heroes
	var found := 0
	var prefix := level_id + ":"
	for k in save.extras:
		if str(k).begins_with(prefix):
			found += 1
	st["extras_found"] = found
	save.level_stats[level_id] = st


func to_dict() -> Dictionary:
	return {
		"level_id": level_id, "hero_id": hero_id, "outcome": outcome, "time": time,
		"deaths": deaths, "damage_taken_q": damage_taken_q, "gold": gold,
		"mats": mats.duplicate(), "xp": xp, "extras": Array(extras),
		"extra_rewards": extra_rewards.duplicate(true), "secrets": Array(secrets),
		"folklore": Array(folklore), "heart_pieces": heart_pieces, "containers": containers,
		"kills": kills.duplicate(), "consumables_used": consumables_used.duplicate(),
		"taken": Array(taken), "opened": Array(opened), "quest_items": Array(quest_items),
		"interacts": interacts.duplicate(), "flags": flags.duplicate(), "key_items": Array(key_items),
	}


static func from_dict(d: Dictionary) -> LevelResult:
	var r := LevelResult.make(str(d.get("level_id", "")), str(d.get("hero_id", "")))
	r.outcome = str(d.get("outcome", "in_progress"))
	r.time = maxf(0.0, float(d.get("time", 0.0)))
	r.deaths = maxi(0, int(d.get("deaths", 0)))
	r.damage_taken_q = maxi(0, int(d.get("damage_taken_q", 0)))
	r.gold = maxi(0, int(d.get("gold", 0)))
	r.xp = maxi(0, int(d.get("xp", 0)))
	r.heart_pieces = maxi(0, int(d.get("heart_pieces", 0)))
	r.containers = maxi(0, int(d.get("containers", 0)))
	r.mats = _counts(d.get("mats", {}))
	r.kills = _counts(d.get("kills", {}))
	r.consumables_used = _counts(d.get("consumables_used", {}))
	r.extras = _strings(d.get("extras", []))
	r.secrets = _strings(d.get("secrets", []))
	r.folklore = _strings(d.get("folklore", []))
	r.taken = _strings(d.get("taken", []))
	r.opened = _strings(d.get("opened", []))
	r.quest_items = _strings(d.get("quest_items", []))
	r.interacts = _counts(d.get("interacts", {}))
	r.key_items = _strings(d.get("key_items", []))
	var fl: Variant = d.get("flags", {})
	if fl is Dictionary:
		for k in fl:
			if bool(fl[k]):
				r.flags[str(k)] = true
	var er: Variant = d.get("extra_rewards", {})
	if er is Dictionary:
		r.extra_rewards = (er as Dictionary).duplicate(true)
	return r


static func _counts(v: Variant) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			var n := int(v[k])
			if n > 0:
				out[str(k)] = n
	return out


static func _strings(v: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if v is Array:
		for x in (v as Array):
			out.append(str(x))
	return out
