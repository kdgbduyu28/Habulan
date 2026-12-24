class_name JournalPanel
extends VBoxContainer
## Ermitanyo's journal (lobby panel): Quests (offered ones to accept, accepted ones with their
## giver, progress bar and reward, Claim when done), Bestiary and Folklore pages. Every change goes to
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
		var b := MenuKit.tab(t.capitalize(), 150)
		b.pressed.connect(show_tab.bind(t))
		bar.add_child(b)
		_tabs[t] = b
	_body = MenuKit.scroll_body(self)
	show_tab("quests")


func show_tab(t: String) -> void:
	tab = t
	for k in _tabs:
		MenuKit.select_tab(_tabs[k], k == t)
	_rebuild()


func initial_focus() -> Control:
	return _tabs[tab]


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


## What can be claimed comes first, then the story, then what is offered, then the rest; paid
## ones are last.
func _build_quests() -> void:
	var list := QuestBook.journal(save)
	_quest_rows(list, "claim")
	_quest_rows(list, "main")
	for id in QuestBook.available(save):
		var d := QuestBook.def(str(id))
		var row := MenuKit.row(_body, true)
		row.add_child(MenuKit.face("ermitanyo", 64))
		var col := MenuKit.text_col(row, 4)
		col.add_child(UiKit.label("New: " + str(d.get("title", id)), 24, UiKit.ACCENT))
		col.add_child(UiKit.body(str(d.get("text", "")), 18))
		col.add_child(MenuKit.amounts(d.get("reward", {}), null, 18))
		row.add_child(_action("Accept", UiKit.ACCENT, accept.bind(str(id))))
	if list.is_empty() and QuestBook.available(save).is_empty():
		_body.add_child(UiKit.label("No quests yet.", 22, UiKit.MUTED))
	_quest_rows(list, "active")
	_quest_rows(list, "claimed")


func _quest_rows(list: Array, stage: String) -> void:
	for q: Dictionary in list:
		var open := "main" if str(q.kind) == "main" else "active"
		if stage == ("claimed" if q.claimed else ("claim" if q.done else open)):
			_quest_row(q)


func _quest_row(q: Dictionary) -> void:
	var id := str(q.id)
	var npc := str(QuestBook.def(id).get("npc", ""))
	var row := MenuKit.row(_body, q.done and not q.claimed)
	row.add_child(MenuKit.face(npc if npc != "" else "ermitanyo", 64))
	var col := MenuKit.text_col(row, 4)
	col.add_child(UiKit.label("%s  [%s]" % [str(q.title), str(q.kind).capitalize()], 24,
			UiKit.MUTED if q.claimed else UiKit.TEXT))
	if q.claimed:
		row.add_child(MenuKit.chip("check", "Claimed", 20, UiKit.OK))
		return
	col.add_child(UiKit.body(str(q.text), 18, UiKit.MUTED))
	var progress := UiKit.hbox(10)
	col.add_child(progress)
	var bar := UiKit.bar(UiKit.OK if q.done else UiKit.ACCENT, 14)
	bar.name = "Progress"
	bar.max_value = int(q.count)
	bar.value = int(q.count) if q.done else int(q.progress)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_child(bar)
	progress.add_child(UiKit.label("Done" if q.done else "%d / %d" % [int(q.progress), int(q.count)], 18,
			UiKit.OK if q.done else UiKit.TEXT))
	col.add_child(MenuKit.amounts(q.get("reward", {}), null, 18))
	if q.done and npc != "":
		# In-level quests are paid by their NPC, not Ermitanyo.
		row.add_child(UiKit.label("Return to the villager", 18, UiKit.ACCENT))
	elif q.done:
		row.add_child(_action("Claim", UiKit.OK, claim.bind(id)))


func _action(text: String, color: Color, on_press: Callable) -> Button:
	var b := UiKit.button(text, color, 22, 130)
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	return b


func _build_bestiary() -> void:
	var list := QuestBook.bestiary(save)
	if list.is_empty():
		_body.add_child(UiKit.label("Defeat a halimaw to learn about it.", 22, UiKit.MUTED))
	for e in list:
		var row := MenuKit.row(_body)
		row.add_child(MenuKit.face(str(e.kind), 80))
		var col := MenuKit.text_col(row)
		col.add_child(UiKit.label(str(e.name), 24))
		col.add_child(UiKit.body(str(e.lore), 18, UiKit.MUTED))
		row.add_child(UiKit.label("Defeated %d" % int(e.kills), 20, UiKit.ACCENT))


func _build_folklore() -> void:
	var list := QuestBook.folklore_pages(save)
	_body.add_child(UiKit.label("Pages found  %d / %d" % [list.size(), Db.folklore().size()], 22, UiKit.ACCENT))
	if list.is_empty():
		_body.add_child(UiKit.label("Folklore pages are hidden in the levels.", 22, UiKit.MUTED))
	for e in list:
		var d: Dictionary = e if e is Dictionary else {}
		var row := MenuKit.row(_body)
		row.add_child(UiKit.icon_rect("journal", 52))
		var col := MenuKit.text_col(row)
		col.add_child(UiKit.label(str(d.get("title", "")), 24, UiKit.ACCENT))
		col.add_child(UiKit.body(str(d.get("text", "")), 18))
