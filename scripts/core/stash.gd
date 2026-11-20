class_name Stash
extends RefCounted
## The roster's shared item storage (equipped items live here too).

const CAPACITY := 60

var _items: Array = [] # of Item


func add(item: Item) -> bool:
	if item == null or is_full() or get_item(item.uid) != null:
		return false
	_items.append(item)
	return true


func take(uid: String) -> Item:
	for i in _items.size():
		if _items[i].uid == uid:
			return _items.pop_at(i)
	return null


func get_item(uid: String) -> Item:
	for it in _items:
		if it.uid == uid:
			return it
	return null


func items() -> Array:
	return _items.duplicate()


func size() -> int:
	return _items.size()


func is_full() -> bool:
	return _items.size() >= CAPACITY


func free_slots() -> int:
	return CAPACITY - _items.size()


func to_dict() -> Dictionary:
	var arr: Array = []
	for it in _items:
		arr.append(it.to_dict())
	return {"items": arr}


static func from_dict(d: Dictionary) -> Stash:
	var s := Stash.new()
	for raw in d.get("items", []):
		if raw is Dictionary:
			s.add(Item.from_dict(raw))
	return s
