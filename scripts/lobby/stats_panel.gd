class_name StatsPanel
extends ScrollContainer
## The hidden playtest numbers (5 taps on the version label): per stage attempts, clears,
## average / best clear time, deaths and which heroes played it.


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 7
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	for h in ["Stage", "Tries", "Clears", "Avg", "Best", "Deaths", "Heroes"]:
		grid.add_child(UiKit.label(h, 20, UiKit.ACCENT))
	for w in Db.worlds():
		if not bool(Db.world(int(w)).get("open", false)):
			continue
		for id in Db.world_node_ids(int(w)):
			var raw_v: Variant = Game.save.stage_stats.get(id, {})
			var row := LobbyMath.stats_row(raw_v if raw_v is Dictionary else {})
			for cell in [id, row.attempts, row.clears, row.avg, row.best, row.deaths, row.heroes]:
				grid.add_child(UiKit.label(str(cell), 18, UiKit.TEXT))
