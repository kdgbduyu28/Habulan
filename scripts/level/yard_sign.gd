class_name YardSign
extends Npc
## The board in the practice yard: Use it to call an enemy, also in the middle of a fight.


func can_talk() -> bool:
	return true


func prompt() -> String:
	return "Call"


func interact(_hero: Hero) -> void:
	var level := get_tree().get_first_node_in_group("level") as Level if is_inside_tree() else null
	if level != null and level.yard != null:
		level.yard.open_foes()
