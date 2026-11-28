class_name JournalPanel
extends VBoxContainer
## Ermitanyo's journal (lobby panel): Quests (offered ones to accept, accepted ones with their
## step, reward and state, Claim when done), Bestiary and Folklore pages. Every change goes to
## the save and is persisted; `changed` tells the lobby to refresh its bar and dots.

signal changed
## A dialogue id to play (quest given / claimed lines), e.g. "quest_m1_claimed".
signal dialogue_requested(id: String)

const TABS: PackedStringArray = ["quests", "bestiary", "folklore"]

var save: SaveGame
var tab := "quests"
var _tabs: Dictionary = {}
var _body: VBoxContainer


func setup(p_save: SaveGame) -> void:
	save = p_save
	add_theme_constant_override("separation", 10)
	var bar := UiKit.hbox(10)
	add_child(bar)
	for t in TABS:
		var b := UiKit.button(t.capitalize(), UiKit.PANEL_LIGHT, 22, 150)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(show_tab.bind(t))
		bar.add_child(b)
		_tabs[t] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = UiKit.vbox(10)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	show_tab("quests")


func show_tab(t: String) -> void:
	tab = t
	for k in _tabs:
		(_tabs[k] as Button).modulate = Color.WHITE if k == t else Color(1, 1, 1, 0.5)
	_rebuild()


func accept(id: String) -> bool:
	if not QuestBook.accept(save, id):
		return false
	Game.persist()
	dialogue_requested.emit("quest_%s_given" % id)
	_rebuild()
	changed.emit()
	return true


func claim(id: String) -> Dictionary:
	var reward := QuestBook.claim(save, id)
	if reward.is_empty():
		return reward
	Game.persist()
	dialogue_requested.emit("quest_%s_claimed" % id)
	_rebuild()
	changed.emit()
	return reward


func _rebuild() -> void:
	var idx := UiKit.focus_index(_body)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match tab:
		"bestiary":
			_build_bestiary()
		"folklore":
			_build_folklore()
		_:
			_build_quests()
	UiKit.restore_focus(_body, idx)


func _build_quests() -> void:
	for id in QuestBook.available(save):
		var d := QuestBook.def(str(id))
		var row := _row()
		var col := _text_col(row)
		col.add_child(UiKit.label("New: " + str(d.get("title", id)), 24, UiKit.ACCENT))
		col.add_child(UiKit.body(str(d.get("text", "")), 18))
		col.add_child(UiKit.label("Reward: " + reward_text(d.get("reward", {})), 17, UiKit.MUTED))
		var b := UiKit.button("Accept", UiKit.ACCENT, 22, 130)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(accept.bind(str(id)))
		row.add_child(b)
	var list := QuestBook.journal(save)
	if list.is_empty() and QuestBook.available(save).is_empty():
		_body.add_child(UiKit.label("No quests yet.", 22, UiKit.MUTED))
	for e in list:
		var q: Dictionary = e
		var row := _row()
		var col := _text_col(row)
		var done_text := "Done: return to the villager" if QuestBook.is_npc_quest(str(q.id)) else "Done: claim it"
		var state := "Claimed" if q.claimed else (done_text if q.done else "%d / %d" % [int(q.progress), int(q.count)])
		col.add_child(UiKit.label("%s  [%s]" % [str(q.title), str(q.kind).capitalize()], 24,
				UiKit.MUTED if q.claimed else UiKit.TEXT))
		col.add_child(UiKit.body(str(q.text), 18, UiKit.MUTED))
		col.add_child(UiKit.label("%s    Reward: %s" % [state, reward_text(q.get("reward", {}))], 17,
				UiKit.OK if q.done else UiKit.MUTED))
		if q.done and not q.claimed and QuestBook.is_npc_quest(str(q.id)):
			# In-level quests are paid by their NPC, not Ermitanyo.
			row.add_child(UiKit.label("Return to the villager", 18, UiKit.MUTED))
		elif q.done and not q.claimed:
			var b := UiKit.button("Claim", UiKit.OK, 22, 130)
			b.focus_mode = Control.FOCUS_ALL
			b.pressed.connect(claim.bind(str(q.id)))
			row.add_child(b)


func _build_bestiary() -> void:
	var list := QuestBook.bestiary(save)
	if list.is_empty():
		_body.add_child(UiKit.label("Defeat a halimaw to learn about it.", 22, UiKit.MUTED))
	for e in list:
		var row := _row()
		row.add_child(UiKit.portrait(str(e.kind), 56))
		var col := _text_col(row)
		col.add_child(UiKit.label("%s  x%d" % [str(e.name), int(e.kills)], 24))
		col.add_child(UiKit.body(str(e.lore), 18, UiKit.MUTED))


func _build_folklore() -> void:
	var list := QuestBook.folklore_pages(save)
	if list.is_empty():
		_body.add_child(UiKit.label("Folklore pages are hidden in the levels.", 22, UiKit.MUTED))
	for e in list:
		var d: Dictionary = e if e is Dictionary else {}
		var row := _row()
		var col := _text_col(row)
		col.add_child(UiKit.label(str(d.get("title", "")), 24, UiKit.ACCENT))
		col.add_child(UiKit.body(str(d.get("text", "")), 18))


func _row() -> HBoxContainer:
	var row := UiKit.hbox(12)
	_body.add_child(row)
	return row


func _text_col(row: HBoxContainer) -> VBoxContainer:
	var col := UiKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	return col


## "60 XP, 40 gold, Wind charm".
static func reward_text(reward: Variant) -> String:
	if not reward is Dictionary:
		return ""
	var parts := PackedStringArray()
	var r: Dictionary = reward
	if r.has("xp"):
		parts.append("%d XP" % int(r.xp))
	for k in r:
		var key := str(k)
		if key == "xp":
			continue
		if key == "charm":
			var c: Variant = Db.charms().get(str(r[k]), {})
			parts.append(str((c as Dictionary).get("name", r[k])) if c is Dictionary else str(r[k]))
		else:
			parts.append("%d %s" % [int(r[k]), key.replace("_", " ")])
	return ", ".join(parts)
