class_name SideWork
extends RefCounted
## Counts World 4's side work (vents, shrine lamps, lost woodcutters) for its quest. Doing it before
## meeting the one who asks takes the quest on, so nothing done is ever lost.


static func count(from: Node, quest_id: String, target: String, text := "") -> void:
	var lv := from.get_tree().get_first_node_in_group("level") as Level if from.is_inside_tree() else null
	if lv == null or target == "":
		return
	var s := lv._save()
	if s != null and quest_id != "" and not bool(QuestBook.state(s, quest_id).get("accepted", false)):
		QuestBook.accept(s, quest_id)
	lv.quest_interact(target)
	if text != "":
		lv._toast(text)
