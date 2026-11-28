extends SceneTree
## Dev check: parsing the same level twice must give the same cells (Db caches the dictionary).

func _initialize() -> void:
	for id in ["1-1", "1-3", "1-B", "1-D"]:
		var before := JSON.stringify(Db.level(id))
		var a := LevelLayout.load_level(id)
		var after := JSON.stringify(Db.level(id))
		var b := LevelLayout.load_level(id)
		var diff := 0
		for r in a.depth:
			for c in a.width:
				if a.cell_at(c, r) != b.cell_at(c, r):
					diff += 1
		print("PARSE ", id, " dict_changed=", before != after, " cell_diffs=", diff, " size=", a.width, "x", a.depth, " / ", b.width, "x", b.depth)
	quit()
