extends SceneTree
## Dev tool: photographs camp and every menu, then a level's HUD and pause menu, for a player who
## has cleared `--through=` worlds.
##   godot --path . --disable-vsync --resolution 1280x720 -s tools/dev/shot_ui.gd -- --test-save --out=/dir --through=2 [--ending]
## --ending photographs the last scene and the credits instead.

var out := "/tmp"


func _initialize() -> void:
	# An error stops the script but not the program: never outlive a minute.
	create_timer(45.0).timeout.connect(quit.bind(1))
	await process_frame
	var through := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--through="):
			through = int(a.substr(10))
	var game := root.get_node("Game")
	for id in Db.dialogue():
		game.save.seen[id] = true
	for w in range(1, through + 1):
		for l in Db.world(w).get("levels", []):
			game.save.cleared[str(l.id)] = true
	game.save.wallet.gold = 940
	if through > 0:
		_live(game.save, through)
	if OS.get_cmdline_user_args().has("--ending"):
		await _ending()
		return
	game.save.seen["ending"] = true
	if through >= 6:
		game.save.upgrades["dawn_seal"] = true
	change_scene_to_file("res://scenes/lobby3d.tscn")
	await _wait(50)
	var lobby = current_scene
	await _shot("camp")
	for p in [["map", "start_adventure"], ["journal", "open_journal"], ["upgrades", "open_upgrades"],
			["skills", "open_skills"], ["equipment", "open_equipment"], ["settings", "open_settings"], ["stats", "open_stats"]]:
		var panel = lobby.call(p[1])
		await _wait(12)
		if p[0] == "skills" and through > 0:
			game.save.profile.level = 14
			for id in ["totoy_firm_grip", "totoy_quick_wrist", "totoy_full_swing", "totoy_arnis_master", "totoy_deep_breath"]:
				panel.learn(id)
			await _wait(6)
			for sc in panel.find_children("*", "ScrollContainer", true, false):
				sc.scroll_vertical = 400
			await _wait(4)
		await _shot(p[0])
		if p[0] == "journal":
			for tab in ["Bestiary", "Folklore"]:
				# Pressing one rebuilds the row, so look each up afresh.
				for b in panel.find_children("*", "Button", true, false):
					if b.text == tab:
						b.pressed.emit()
						break
				await _wait(12)
				await _shot("journal_" + tab.to_lower())
		if p[0] == "map":
			panel.open_level("%d-1" % mini(through + 1, 6))
			await _wait(12)
			await _shot("level_card")
			lobby.close_top()
			if through >= 6:
				var six = panel.open_nights()
				await _wait(12)
				await _shot("nights")
				load("res://scripts/core/charms.gd").give(game.save, "six_nights_charm")
				game.save.level_stats["long_nights:nene"] = {"best_time": 214.3}
				six.pick(true)
				await _wait(12)
				await _shot("nights_long")
				game.save.level_stats.erase("long_nights:nene")
		while lobby.panel_count() > 0:
			lobby.close_top()
			await _wait(2)
	game.level_id = "%d-1" % maxi(1, mini(through + 1, 6))
	change_scene_to_file("res://scenes/level.tscn")
	await _wait(60)
	await _shot("hud")
	if through >= 6:
		game.play_nights("nene")
		await _wait(60)
		await _shot("nights_clock")
		current_scene.pause()
		await _wait(8)
		await _shot("nights_pause")
		current_scene.resume()
		current_scene.night.boss_down()
		await _wait(20)
		await _shot("nights_next")
		game.nights.night = 5
		change_scene_to_file("res://scenes/level.tscn")
		game.level_id = "6-B"
		await _wait(60)
		current_scene.night.boss_down()
		current_scene.night._finish()
		await _wait(12)
		await _shot("nights_won")
	quit()


## What a player with `through` worlds behind them would have.
func _live(save, through: int) -> void:
	# By path: naming WorldPacks or QuestBook here would load the game before its autoloads exist.
	var packs = load("res://scripts/worlds/world_packs.gd")
	var book = load("res://scripts/core/quest_book.gd")
	for m in load("res://scripts/core/wallet.gd").MATERIALS:
		save.wallet.mats[m] = 9
	save.profile.add_xp(700 * through * through)
	for q in range(1, through * 6 + 1):
		book.refresh(save)
		for e in book.journal(save):
			if bool(e.get("done", false)) or str(e.get("kind", "")) == "main":
				book._progress_to(save, str(e.id), 99)
				book.claim(save, str(e.id))
	for i in packs.every_item():
		save.upgrades[i] = true
	for k in Db.enemies():
		save.bestiary[k] = 12
	for p in Db.folklore():
		save.folklore[p] = true
	for c in Db.charms():
		if not save.charms.get("owned") is Dictionary:
			save.charms["owned"] = {}
		save.charms.owned[c] = true


func _ending() -> void:
	change_scene_to_file("res://scenes/lobby3d.tscn")
	await _wait(60)
	await _shot("ending_talk")
	# Skip each talk until the credits roll, as a hurried player would.
	var credits: Node = null
	for i in 200:
		await _wait(5)
		for n in root.find_children("*", "CanvasLayer", true, false) + root.find_children("*", "Control", true, false):
			var kind := str(n.get_script().get_global_name()) if is_instance_valid(n) and n.get_script() != null else ""
			if kind == "Credits":
				credits = n
			elif kind == "DialogueBox":
				n.skip()
		if credits != null:
			break
	print("credits ", credits)
	for i in 3:
		await create_timer(5.0).timeout
		await _shot("credits_%d" % i)
	if is_instance_valid(credits):
		credits.close()
	await create_timer(3.0).timeout
	await _shot("credits_after")
	quit()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, id])
