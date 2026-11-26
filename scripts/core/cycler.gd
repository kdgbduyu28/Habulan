class_name Cycler
extends RefCounted
## Cycles through a fixed list of names (Nene's ammo, Teks's spells). Starts on the first entry
## and wraps. An empty list is safe: current() and next() return "".

var entries: PackedStringArray = PackedStringArray()
var index := 0


func _init(p_entries: PackedStringArray = PackedStringArray()) -> void:
	entries = p_entries
	index = 0


func current() -> String:
	if entries.is_empty():
		return ""
	return entries[clampi(index, 0, entries.size() - 1)]


## Moves to the next entry (wrapping) and returns it.
func next() -> String:
	if entries.is_empty():
		return ""
	index = (index + 1) % entries.size()
	return entries[index]
