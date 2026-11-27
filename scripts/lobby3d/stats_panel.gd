class_name StatsPanel
extends VBoxContainer
## The hidden playtest stats screen (5 taps on the version label in Settings): per level,
## attempts, clears, best time, deaths, heroes used and extras found (save.level_stats).

var save: SaveGame
## Level id -> its row Label (tests read them).
var rows: Dictionary = {}


func setup(p_save: SaveGame) -> void:
	save = p_save
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var body := UiKit.vbox(10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	if save.level_stats.is_empty():
		body.add_child(UiKit.label("No runs recorded yet.", 22, UiKit.MUTED))
	for id in save.level_stats:
		var l := UiKit.body(row_text(str(id), save.level_stats[id]), 19)
		body.add_child(l)
		rows[str(id)] = l


## "1-1  attempts 3  clears 1  best 1:02.4  deaths 2  heroes totoy 2, nene 1  extras 1".
static func row_text(id: String, st: Variant) -> String:
	var d: Dictionary = st if st is Dictionary else {}
	var best := float(d.get("best_time", -1.0))
	var heroes := PackedStringArray()
	var h: Variant = d.get("heroes", {})
	if h is Dictionary:
		for k in h:
			heroes.append("%s %d" % [str(k), int(h[k])])
	return "%s   attempts %d   clears %d   best %s   deaths %d   heroes %s   extras %d" % [
		id, int(d.get("attempts", 0)), int(d.get("clears", 0)),
		Level.format_time(best) if best >= 0.0 else "—", int(d.get("deaths", 0)),
		", ".join(heroes) if not heroes.is_empty() else "—", int(d.get("extras_found", 0))]
