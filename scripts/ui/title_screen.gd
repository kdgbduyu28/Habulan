extends Node3D
## Title: a slow orbit over a little dungeon diorama, Continue / New Game / Settings.

var _pivot: Node3D
var _confirm: Control
var _ui: CanvasLayer


func _ready() -> void:
	Lighting.add_to(self, "dungeon", "#ffb36b")
	RoomBuilder.build({"size": [3, 3], "waves": [], "decor": ["pillar", "barrel_large", "candle_triple", "chest_gold"]},
		Vector3(0, 0, 6), self, Db.dungeon("punso_ng_duwende"), {"entry": false, "exit": true, "seed": 3})
	for spot in [[Vector3(-1.2, 0, 1.2), "Barbarian.glb"], [Vector3(0.2, 0, 0.6), "Mage.glb"],
			[Vector3(1.6, 0, 1.4), "Rogue_Hooded.glb"]]:
		var m := Models.instance("res://assets/kaykit/characters/" + spot[1])
		m.position = spot[0]
		m.rotation.y = randf_range(-0.4, 0.4)
		add_child(m)
		var p := Models.anim_player(m)
		if p != null:
			Models.loop_animations(p)
			p.play("Idle")
	_pivot = Node3D.new()
	_pivot.position = Vector3(0, 1, 0)
	add_child(_pivot)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 50
	cam.position = Vector3(0, 7.5, 7.5)
	_pivot.add_child(cam)
	cam.look_at(Vector3(0, 1, 0))
	Audio.music("overworld")
	_build_ui()


func _process(delta: float) -> void:
	_pivot.rotation.y += delta * 0.12


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var col := UiKit.vbox(18)
	col.anchor_left = 0.08
	col.anchor_right = 0.92
	col.anchor_top = 0.08
	col.anchor_bottom = 0.95
	_ui.add_child(col)
	var title := UiKit.label("HABULAN", 88, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 14)
	col.add_child(title)
	col.add_child(UiKit.label("Chase the aswang back into the dark", 24, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	if Game.has_save_file():
		var h := Game.save.active()
		var cont := UiKit.button("Continue - %s Lv %d" % [h.display_name(), h.level], UiKit.ACCENT, 28)
		cont.pressed.connect(Game.go_overworld)
		col.add_child(cont)
	var new_b := UiKit.button("New Game", UiKit.PANEL_LIGHT if Game.has_save_file() else UiKit.ACCENT, 26)
	new_b.pressed.connect(_on_new)
	col.add_child(new_b)
	var ver := UiKit.label("v%s · art: KayKit (CC0) · sound: Kenney, beardalaxy (CC0)" %
		ProjectSettings.get_setting("application/config/version", "0.1.0"), 16, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	ver.mouse_filter = Control.MOUSE_FILTER_STOP
	ver.gui_input.connect(_on_version_tap)
	col.add_child(ver)


var _taps := 0


## Five taps on the version line open the performance check scene.
func _on_version_tap(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_taps += 1
		if _taps >= 5:
			get_tree().change_scene_to_file("res://scenes/debug/perf_spike.tscn")


func _on_new() -> void:
	if not Game.has_save_file():
		Game.new_game()
		Game.go_overworld()
		return
	if _confirm != null:
		return
	_confirm = UiKit.dimmer(0.7)
	_ui.add_child(_confirm)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var panel := UiKit.panel()
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)
	var box := UiKit.vbox(14)
	panel.add_child(box)
	box.add_child(UiKit.label("Start over?", 34, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.body("This erases all three heroes, their gear and gold.", 22))
	var yes := UiKit.button("Yes, start a new game", UiKit.DANGER, 24)
	yes.pressed.connect(func():
		Game.new_game()
		Game.go_overworld())
	box.add_child(yes)
	var no := UiKit.button("Keep my save", UiKit.PANEL_LIGHT, 24)
	no.pressed.connect(func():
		_confirm.queue_free()
		_confirm = null)
	box.add_child(no)
