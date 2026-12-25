class_name DawnTrials
extends RefCounted
## What the Dawn Seal opens: a switch on the world map. While it is on, every level already
## cleared comes back harder and pays more. The switch is a save flag, so old saves simply have it
## off, and nothing about a level itself changes.

const ITEM := "dawn_seal"
const FLAG := "dawn_trials"
const HP := 1.6
const EXTRA_Q := 1
## Extra gold a foe leaves, as a share of what it usually drops, and the least it is.
const GOLD := 1.5
const GOLD_MIN := 3
const BOSS_GOLD := 150


static func is_known(save: SaveGame) -> bool:
	return save != null and bool(save.upgrades.get(ITEM, false))


static func is_on(save: SaveGame) -> bool:
	return is_known(save) and bool(save.flags.get(FLAG, false))


static func toggle(save: SaveGame) -> bool:
	if not is_known(save):
		return false
	save.flags[FLAG] = not is_on(save)
	Game.persist()
	return is_on(save)


## Whether `level_id` would be played as a trial now.
static func applies(save: SaveGame, level_id: String) -> bool:
	return is_on(save) and save.cleared.has(level_id)


static func bonus_for(def: Dictionary) -> int:
	if str(def.get("brain", "")).begins_with("boss"):
		return BOSS_GOLD
	var g: Array = def.get("gold", [0, 0])
	return maxi(GOLD_MIN, roundi((float(g[0]) + float(g[-1])) * 0.5 * GOLD))


## Makes this visit a trial, when it is one: also for foes that appear later.
static func apply(level: Level) -> void:
	if level == null or level.layout == null or Game.nights != null or not applies(Game.save, level.layout.id):
		return
	var toughen := func(n: Node) -> void:
		if n is Enemy:
			harden(n as Enemy, level)
	for n in level.get_tree().get_nodes_in_group("enemies"):
		toughen.call(n)
	if level._enemies != null:
		level._enemies.child_entered_tree.connect(func(n: Node) -> void: toughen.call_deferred(n))
	level._toast("Dawn trial: tougher foes, more gold.")


static func harden(e: Enemy, level: Level) -> void:
	if e.has_meta("dawn") or not e.is_alive():
		return
	e.set_meta("dawn", true)
	e.max_hp = roundi(e.max_hp * HP)
	e.hp = roundi(e.hp * HP)
	e._def["damage_q"] = int(e._def.get("damage_q", 1)) + EXTRA_Q
	e._def_fast["damage_q"] = e._def["damage_q"]
	var gold := bonus_for(e._def)
	e.died.connect(func() -> void:
		if is_instance_valid(level) and level.result != null:
			level.result.gold += gold)


## The switch under the world map's panels, once the seal is held.
static func add_switch(map: Control, save: SaveGame) -> void:
	if not is_known(save):
		return
	var row := UiKit.hbox(14)
	row.name = "DawnTrials"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := UiKit.button("", Color("#ffc23a"), 22, 240)
	b.name = "Switch"
	var show := func() -> void:
		b.text = "Dawn trials: " + ("ON" if is_on(save) else "off")
	b.pressed.connect(func() -> void:
		toggle(save)
		show.call())
	show.call()
	row.add_child(b)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var note := UiKit.body("Levels you have cleared come back harder and pay more gold.", 18)
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note)
	map.add_child(row)
