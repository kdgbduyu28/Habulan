class_name QuestsPanel
extends VBoxContainer
## Ermitanyo's board: quests with progress and Claim, and a bestiary of the monsters met.

signal changed

var _tab := "quests"
var _list: VBoxContainer
var _tabs: HBoxContainer
var _result: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	Quests.refresh(Game.save)
	var head := UiKit.hbox(14)
	add_child(head)
	head.add_child(LobbyArt.npc_portrait("ermitanyo", 84))
	var say := UiKit.vbox(2)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(say)
	say.add_child(UiKit.label("Ermitanyo", 28, UiKit.ACCENT))
	say.add_child(UiKit.body("\"Finish what you start, anak, and the forest will remember it.\"", 20, UiKit.MUTED))
	_tabs = UiKit.hbox(8)
	add_child(_tabs)
	_result = UiKit.body("", 20, UiKit.OK)
	_result.visible = false
	add_child(_result)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = UiKit.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_refresh()


func _refresh() -> void:
	var focus_idx := UiKit.focus_index(self)
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for t in [["quests", "Quests"], ["bestiary", "Bestiary"]]:
		var key: String = t[0]
		var b := UiKit.button(t[1], UiKit.ACCENT if key == _tab else UiKit.PANEL_LIGHT, 22, 160)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(func(): _switch(key))
		_tabs.add_child(b)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if _tab == "quests":
		_fill_quests()
	else:
		_fill_bestiary()
	UiKit.restore_focus(self, focus_idx)


func _switch(key: String) -> void:
	_tab = key
	_result.visible = false
	_refresh()


func _fill_quests() -> void:
	var quests := Quests.visible(Game.save)
	if quests.is_empty():
		_list.add_child(UiKit.body("No quests right now. Clear more stages and come back.", 22, UiKit.MUTED))
	for q: Dictionary in quests:
		_list.add_child(_quest_row(q))


func _quest_row(q: Dictionary) -> Control:
	var done := bool(q.get("done", false))
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 14, 12)
	if done:
		p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_LIGHT, 14, 3, UiKit.OK, 12))
	var row := UiKit.hbox(12)
	p.add_child(row)
	var info := UiKit.vbox(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var kind := "Main" if str(q.get("kind", "side")) == "main" else "Side"
	info.add_child(UiKit.label("%s  (%s)" % [str(q.get("title", "")), kind], 24, UiKit.TEXT))
	info.add_child(UiKit.body(str(q.get("text", "")), 18, UiKit.MUTED))
	var goal: Dictionary = q.get("goal", {})
	var target := LobbyMath.goal_target(goal)
	var prog := int(q.get("progress", 0))
	if target > 1:
		var bar := UiKit.bar(UiKit.ACCENT, 16)
		bar.max_value = target
		bar.value = prog
		info.add_child(bar)
		info.add_child(UiKit.label("%d / %d" % [prog, target], 16, UiKit.MUTED))
	info.add_child(UiKit.label("Reward: " + reward_text(q.get("reward", {})), 18, UiKit.ACCENT))
	var id := str(q.get("id", ""))
	var claim := UiKit.button("Claim", UiKit.OK, 22, 130)
	claim.focus_mode = Control.FOCUS_ALL
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim.visible = done
	claim.pressed.connect(func(): _claim(id))
	row.add_child(claim)
	return p


static func reward_text(rw: Dictionary) -> String:
	var parts: Array = []
	if int(rw.get("coins", 0)) > 0:
		parts.append("%d coins" % int(rw.coins))
	if int(rw.get("crystals", 0)) > 0:
		parts.append("%d crystals" % int(rw.crystals))
	if int(rw.get("xp", 0)) > 0:
		parts.append("%d XP" % int(rw.xp))
	if rw.has("item_rarity"):
		parts.append("%s gear" % str(rw.item_rarity))
	return ", ".join(parts) if not parts.is_empty() else "-"


func _claim(id: String) -> void:
	var res := Quests.claim(Game.save, id, Game.rng)
	if res.is_empty():
		Audio.sfx("error")
		return
	Audio.sfx("coin")
	Game.persist()
	var lines: Array = ["Claimed: " + reward_text({"coins": res.coins + res.item_coins,
			"crystals": res.crystals, "xp": res.xp})]
	if res.item != null:
		lines.append("Found %s." % (res.item as Item).display_name())
	for qid in res.unlocked_done:
		lines.append("Ready to claim: %s" % str(Db.quests().get(str(qid), {}).get("title", qid)))
	_result.text = "\n".join(lines)
	_result.visible = true
	changed.emit()
	_refresh()


func _fill_bestiary() -> void:
	var ids: Array = Db.enemies().keys()
	ids.sort()
	for id in ids:
		var met: bool = Game.save.bestiary.has(str(id))
		var e := Db.enemy(str(id))
		var p := UiKit.panel(UiKit.PANEL_LIGHT, 14, 12)
		var row := UiKit.hbox(12)
		p.add_child(row)
		row.add_child(UiKit.portrait(str(id), 64) if met else UiKit.portrait("?", 64))
		var info := UiKit.vbox(3)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UiKit.label(str(e.get("name", "?")) if met else "???", 24, UiKit.TEXT if met else UiKit.MUTED))
		if met:
			info.add_child(UiKit.body(str(e.get("lore", "")), 18, UiKit.MUTED))
			info.add_child(UiKit.body("Weakness: " + str(e.get("weakness", "")), 18, UiKit.ACCENT))
		else:
			info.add_child(UiKit.body("You have not met this one yet.", 18, UiKit.MUTED))
		_list.add_child(p)
