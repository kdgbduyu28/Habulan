class_name Lobby3D
extends Node3D
## The home screen: a campfire clearing at night. The three heroes sit around Ermitanyo's fire;
## Tao sits at his cart at the edge. Tap / click a hero (or left / right, d-pad) to select them:
## they stand up (a model cheers, then idles), and a gold ring and a "P1" label appear; the choice goes to
## save.selected_hero. The overlay has the top bar (gold, materials, level + XP), the hero card,
## the right menu (Journal, Upgrades, Equipment, Settings, Exit) with red dots, and START
## ADVENTURE (the world map). Panels are modal PanelFrames on a stack: Back / Esc / Android back
## closes the top one, and with none open asks "Exit?" (not on web). The first visit plays the
## `intro` dialogue once.
##
## Tests drive it without mouse raycasts: select_hero(), activate(), start_adventure(),
## open_journal() ..., back(), top_content().

const FLOOR_COLOR := Color("#3b4a3f")
const FLOOR_RADIUS := 7.0
const STAND_TIME := 0.3
const SIT_SCALE := Vector3(1.0, 0.72, 1.0)
const SWAY_DEG := 2.0
const SWAY_PERIOD := 10.0
const GOLD := Color("#e0b040")
const TREE_COUNT := 16
## Seat positions around the fire (the fire is at the origin, the camera looks from +Z).
const SEAT_POS := {
	"totoy": Vector3(-2.3, 0.0, 0.9), "nene": Vector3(0.0, 0.0, -2.2), "teks": Vector3(2.3, 0.0, 0.9),
}
const ERMITANYO_POS := Vector3(-1.5, 0.0, -1.9)
const TAO_POS := Vector3(4.2, 0.0, -2.6)
const CAMERA_POS := Vector3(0.0, 3.6, 8.2)
const CAMERA_LOOK := Vector3(0.0, 0.7, -0.6)

## Fakeable web check: Exit is hidden and Back never asks "Exit?" on web.
var is_web: bool = OS.has_feature("web")
## Hero id -> seat Node3D (its child "Figure" stands up when selected).
var seats: Dictionary = {}
## "ermitanyo" / "tao" -> Node3D.
var npcs: Dictionary = {}
var campfire: Campfire
var camera: Camera3D
## True when this lobby played the intro dialogue.
var played_intro := false
var start_button: Button
var exit_button: Button
## "journal" / "upgrades" / "equipment" / "settings" / "exit" -> Button.
var menu_buttons: Dictionary = {}
## "journal" / "upgrades" -> red dot Control.
var dots: Dictionary = {}
var hero_card: HeroCard
## The "Resume <level> at checkpoint?" prompt while it is open.
var resume_prompt: PanelFrame = null

var _selected := ""
var _pivot: Node3D
var _ring: MeshInstance3D
var _p1: Label3D
var _layer: CanvasLayer
var _overlay: Control
var _panel_root: Control
var _stack: Array[PanelFrame] = []
var _gold_label: Label
var _mats_label: Label
var _level_label: Label
var _xp_bar: ProgressBar
var _toast: Label
var _toast_t := 0.0
var _t := 0.0
## Dialogues playing right now (the overlay can't take focus meanwhile).
var _dialogues := 0


func _ready() -> void:
	add_to_group("lobby")
	_build_world()
	_build_overlay()
	var saved := _save().selected_hero if _save() != null else "totoy"
	var hero := saved if Db.HERO_IDS.has(saved) else "totoy"
	select_hero(hero, false)
	refresh()
	_show_summary()
	Audio.music("lobby")
	Audio.ambience({"night": 0.5})
	if Game.reopen_map:
		Game.reopen_map = false
		start_adventure()
	if Game.has_resume():
		offer_resume()
	_maybe_intro()
	_focus_start()


func _save() -> SaveGame:
	return Game.save


# --- the 3D clearing ---------------------------------------------------------------------------

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0b0a14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#2a2f4a")
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#10131f")
	env.fog_depth_begin = 9.0
	env.fog_depth_end = 22.0
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color("#9fb0ff")
	moon.light_energy = 0.35
	moon.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	add_child(moon)
	var ground := MeshInstance3D.new()
	ground.name = "Clearing"
	var disc := CylinderMesh.new()
	disc.top_radius = FLOOR_RADIUS
	disc.bottom_radius = FLOOR_RADIUS
	disc.height = 0.1
	disc.radial_segments = 48
	ground.mesh = disc
	ground.material_override = Toon.material(FLOOR_COLOR, false)
	ground.position = Vector3(0.0, -0.05, 0.0)
	add_child(ground)
	_build_trees()
	campfire = Campfire.new()
	campfire.name = "Campfire"
	add_child(campfire)
	for id in Db.HERO_IDS:
		var seat := Campfire.make_hero_seat(id)
		seat.position = SEAT_POS.get(id, Vector3.ZERO)
		add_child(seat)
		_face_fire(seat)
		var seat_fig := seat.get_node("Figure") as Figure
		if not seat_fig.is_model():
			seat_fig.scale = SIT_SCALE  # a placeholder sits by squashing
		seats[id] = seat
	var erm := Campfire.make_ermitanyo()
	erm.position = ERMITANYO_POS
	add_child(erm)
	_face_fire(erm)
	npcs["ermitanyo"] = erm
	var tao := Campfire.make_tao()
	tao.position = TAO_POS
	add_child(tao)
	_face_fire(tao)
	npcs["tao"] = tao
	_ring = MeshInstance3D.new()
	_ring.name = "SelectRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.52
	_ring.mesh = torus
	_ring.material_override = Toon.material(GOLD, false, GOLD)
	_ring.position.y = 0.03
	add_child(_ring)
	_p1 = Label3D.new()
	_p1.name = "P1"
	_p1.text = "P1"
	_p1.font_size = 64
	_p1.modulate = GOLD
	_p1.outline_size = 12
	_p1.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_p1.no_depth_test = true
	add_child(_p1)
	_pivot = Node3D.new()
	_pivot.name = "CameraPivot"
	add_child(_pivot)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 50.0
	_pivot.add_child(camera)
	camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK, Vector3.UP)
	camera.current = true


## Nose (-Z) toward the fire at the origin.
func _face_fire(n: Node3D) -> void:
	var to := -n.position
	to.y = 0.0
	if to.length() > 0.01:
		n.rotation.y = atan2(-to.x, -to.z)


func _build_trees() -> void:
	var trunk_col := Color("#4a3426")
	for i in TREE_COUNT:
		var a := TAU * float(i) / float(TREE_COUNT) + 0.2 * sin(float(i) * 2.3)
		var r := FLOOR_RADIUS + 0.8 + 1.2 * absf(sin(float(i) * 1.7))
		var at := Vector3(cos(a) * r, 0.0, sin(a) * r)
		# Leave the camera's side of the ring open: a tree there puts the camera inside it.
		if Vector2(at.x, at.z).distance_to(Vector2(CAMERA_POS.x, CAMERA_POS.z)) < 4.5:
			continue
		var tree := Node3D.new()
		tree.name = "Tree%d" % i
		tree.position = at
		var h := 1.0 + 0.4 * absf(cos(float(i) * 3.1))
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.14
		tm.bottom_radius = 0.2
		tm.height = 1.4
		trunk.mesh = tm
		trunk.material_override = Toon.material(trunk_col)
		trunk.position.y = 0.7
		tree.add_child(trunk)
		for k in 2:
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = (1.1 - 0.3 * k) * h
			cm.height = 2.0 * h
			cone.mesh = cm
			cone.material_override = Toon.material(Color("#1f3a2a").lightened(0.06 * k))
			cone.position.y = 1.4 + (0.9 * k + 0.9) * h
			tree.add_child(cone)
		add_child(tree)


func _process(delta: float) -> void:
	_t += delta
	if _pivot != null:
		_pivot.rotation.y = deg_to_rad(SWAY_DEG) * sin(TAU * _t / SWAY_PERIOD)
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0 and _toast != null:
			_toast.text = ""


# --- selecting -------------------------------------------------------------------------------

## The selected hero id.
func selected() -> String:
	return _selected


## Selects `id`: it stands up (0.3 s), the ring and "P1" move to it, the previous one sits down,
## and the choice is saved (Game.select_hero persists it).
func select_hero(id: String, animate := true) -> void:
	if not seats.has(id):
		return
	var prev := _selected
	_selected = id
	Game.select_hero(id)
	if prev != "" and prev != id:
		_set_standing(prev, false, animate)
	_set_standing(id, true, animate)
	var seat: Node3D = seats[id]
	_ring.position = Vector3(seat.position.x, 0.03, seat.position.z)
	_p1.position = seat.position + Vector3(0.0, 1.75, 0.0)
	if hero_card != null:
		hero_card.show_hero(_save(), id)


## True when the hero's figure is standing.
func is_standing(id: String) -> bool:
	if not seats.has(id):
		return false
	var fig := (seats[id] as Node3D).get_node("Figure") as Node3D
	return bool(fig.get_meta("standing", false))


func _set_standing(id: String, on: bool, animate: bool) -> void:
	var fig := (seats[id] as Node3D).get_node("Figure") as Node3D
	fig.set_meta("standing", on)
	if fig is Figure and (fig as Figure).is_model():
		# A model stands by its clips: cheer on a fresh pick (then idle), sit when let go.
		var f := fig as Figure
		f.scale = Vector3.ONE
		if not on:
			f.play("sit")
		elif animate:
			f.play("cheer")
		else:
			f.play("idle")
		return
	var want := Vector3.ONE if on else SIT_SCALE
	if animate and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(fig, "scale", want, STAND_TIME)
	else:
		fig.scale = want


## Steps the selection left / right around the fire.
func cycle_hero(step: int) -> void:
	var i := Db.HERO_IDS.find(_selected)
	var n := Db.HERO_IDS.size()
	select_hero(Db.HERO_IDS[(i + step + n) % n])


## A tap on `id` (from the raycast): a hero selects; Ermitanyo opens the journal; Tao, his cart.
func activate(id: String) -> void:
	if seats.has(id):
		select_hero(id)
	elif id == "ermitanyo":
		open_journal()
	elif id == "tao":
		open_upgrades()


## What is under `screen_pos` (a pick area's "pick_id"), or "".
func pick_at(screen_pos: Vector2) -> String:
	if camera == null or not is_inside_tree():
		return ""
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 60.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Campfire.PICK_LAYER)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is Node:
		return ""
	return str((hit.collider as Node).get_meta("pick_id", ""))


# --- overlay ---------------------------------------------------------------------------------

func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "Overlay"
	_layer.layer = 10
	add_child(_layer)
	_overlay = _full_rect()
	_layer.add_child(_overlay)
	# Top bar.
	var top := UiKit.panel(Color(UiKit.PANEL, 0.85), 16, 12)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 12
	_overlay.add_child(top)
	var bar := UiKit.hbox(24)
	top.add_child(bar)
	_gold_label = UiKit.label("", 26, UiKit.ACCENT)
	bar.add_child(_gold_label)
	_mats_label = UiKit.label("", 22, UiKit.TEXT)
	_mats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_mats_label)
	_level_label = UiKit.label("", 24, UiKit.TEXT)
	bar.add_child(_level_label)
	_xp_bar = UiKit.bar(UiKit.ACCENT, 18)
	_xp_bar.custom_minimum_size = Vector2(220, 18)
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_xp_bar)
	# Toast under the bar.
	_toast = UiKit.label("", 24, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.offset_top = 86
	_overlay.add_child(_toast)
	# Hero card, bottom left.
	hero_card = HeroCard.new()
	hero_card.anchor_top = 1.0
	hero_card.anchor_bottom = 1.0
	hero_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hero_card.offset_left = 16
	hero_card.offset_top = -16
	hero_card.offset_bottom = -16
	_overlay.add_child(hero_card)
	# Right menu.
	var menu := UiKit.vbox(10)
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.anchor_top = 0.5
	menu.anchor_bottom = 0.5
	menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	menu.offset_left = -16
	menu.offset_right = -16
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(menu)
	var entries := [["journal", "Journal", open_journal], ["upgrades", "Upgrades (Tao)", open_upgrades],
			["equipment", "Equipment", open_equipment], ["settings", "Settings", open_settings],
			["exit", "Exit", open_exit_prompt]]
	for e in entries:
		var b := UiKit.button(str(e[1]), UiKit.PANEL_LIGHT, 22, 230)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(e[2])
		menu.add_child(b)
		menu_buttons[str(e[0])] = b
		if str(e[0]) == "journal" or str(e[0]) == "upgrades":
			var dot := Panel.new()
			dot.add_theme_stylebox_override("panel", UiKit.box(UiKit.DANGER, 9, 2, Color.WHITE, 0))
			dot.size = Vector2(18, 18)
			dot.position = Vector2(222, -4)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.visible = false
			b.add_child(dot)
			dots[str(e[0])] = dot
	exit_button = menu_buttons["exit"]
	# START ADVENTURE, bottom right.
	start_button = UiKit.button("START ADVENTURE", UiKit.ACCENT, 34, 360)
	start_button.custom_minimum_size = Vector2(360, 84)
	start_button.focus_mode = Control.FOCUS_ALL
	start_button.anchor_left = 1.0
	start_button.anchor_right = 1.0
	start_button.anchor_top = 1.0
	start_button.anchor_bottom = 1.0
	start_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	start_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	start_button.offset_left = -16
	start_button.offset_top = -16
	start_button.offset_right = -16
	start_button.offset_bottom = -16
	start_button.pressed.connect(start_adventure)
	_overlay.add_child(start_button)
	# Panels sit above everything else in the overlay.
	_panel_root = _full_rect()
	_layer.add_child(_panel_root)


## A full-screen Control that lets clicks through to the 3D scene.
static func _full_rect() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Rereads the save: top bar, hero card, red dots, Exit visibility.
func refresh() -> void:
	var s := _save()
	if s == null:
		return
	_gold_label.text = "Gold %d" % s.wallet.gold
	var parts := PackedStringArray()
	for m in Wallet.MATERIALS:
		parts.append("%s %d" % [str(m).replace("_", " ").capitalize(), s.wallet.amount(str(m))])
	_mats_label.text = "   ".join(parts)
	_level_label.text = "Lv %d" % s.profile.level
	_xp_bar.max_value = Profile.xp_to_next(s.profile.level)
	_xp_bar.value = s.profile.xp
	(dots["journal"] as Control).visible = QuestBook.has_dot(s)
	(dots["upgrades"] as Control).visible = Upgrades.has_dot(s)
	exit_button.visible = not is_web
	if hero_card != null and _selected != "":
		hero_card.show_hero(s, _selected)


func toast(text: String, seconds := 4.0) -> void:
	_toast.text = text
	_toast_t = seconds


func _show_summary() -> void:
	var text := Game.summary_text(Game.last_summary)
	Game.last_summary = {}
	if text != "":
		toast(text)


# --- panels ------------------------------------------------------------------------------------

## Opens `content` in a modal PanelFrame on top of the stack.
func open_panel(title: String, content: Control, width := 1000.0, height := 600.0) -> PanelFrame:
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var f := PanelFrame.make(title, content, vp, width, height)
	f.set_meta("content", content)
	f.closed.connect(_on_frame_closed.bind(f))
	_panel_root.add_child(f)
	_stack.append(f)
	set_overlay_focus(false)
	f.close_button.grab_focus.call_deferred()
	return f


## The overlay's own buttons (menu, START) take focus only while nothing modal is open, so
## arrows and Enter / A can't reach them behind a panel's dimmer or a dialogue.
func set_overlay_focus(on: bool) -> void:
	var list: Array = menu_buttons.values()
	list.append(start_button)
	for b in list:
		if b is Control:
			if not on and (b as Control).has_focus():
				(b as Control).release_focus()
			(b as Control).focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE


## START gets focus when no panel or dialogue is open (checked again after the deferral).
func _focus_start() -> void:
	if not _stack.is_empty() or _dialogue_playing():
		return
	set_overlay_focus(true)
	_grab_start.call_deferred()


func _grab_start() -> void:
	if is_instance_valid(start_button) and _stack.is_empty() and not _dialogue_playing():
		start_button.grab_focus()


func _on_frame_closed(f: PanelFrame) -> void:
	_stack.erase(f)
	var s := _save()
	if s != null and s.selected_hero != _selected and seats.has(s.selected_hero):
		select_hero(s.selected_hero)  # changed on a level panel
	refresh()
	if _stack.is_empty() and start_button != null:
		_focus_start()


func panel_count() -> int:
	return _stack.size()


## The content Control of the top panel, or null.
func top_content() -> Control:
	if _stack.is_empty():
		return null
	var c: Variant = _stack.back().get_meta("content")
	return c if c is Control else null


## Closes the top panel. False when none is open.
func close_top() -> bool:
	if _stack.is_empty():
		return false
	var f: PanelFrame = _stack.pop_back()
	f.close()
	return true


## Back / Esc / Android back: the top panel closes; with none, "Exit?" (never on web).
func back() -> void:
	if close_top():
		return
	if not is_web:
		open_exit_prompt()


func start_adventure() -> WorldMap:
	var map := WorldMap.new()
	map.setup(_save())
	map.level_requested.connect(_on_level_requested)
	open_panel("World map", map, 1200.0, 660.0)
	return map


func _on_level_requested(panel: LevelPanel) -> void:
	open_panel(str(Campaign.card(_save(), panel.level_id).name), panel, 760.0, 560.0)


func open_journal() -> JournalPanel:
	var j := JournalPanel.new()
	j.setup(_save())
	j.changed.connect(refresh)
	j.dialogue_requested.connect(play_dialogue)
	open_panel("Ermitanyo's journal", j)
	return j


func open_upgrades() -> TaoPanel:
	var t := TaoPanel.new()
	t.setup(_save())
	t.changed.connect(refresh)
	open_panel("Misteryosong Tao", t)
	_play_once("tao_greet")
	return t


func open_equipment() -> EquipmentPanel:
	var e := EquipmentPanel.new()
	e.setup(_save(), _selected)
	e.changed.connect(refresh)
	open_panel("Equipment", e)
	return e


func open_settings() -> SettingsPanel:
	var s := SettingsPanel.new()
	s.setup(_save())
	s.stats_requested.connect(open_stats)
	open_panel("Settings", s)
	return s


## The hidden playtest stats screen.
func open_stats() -> StatsPanel:
	var p := StatsPanel.new()
	p.setup(_save())
	open_panel("Playtest stats", p)
	return p


## "Resume <level name> at checkpoint?" with Resume / Discard (a save.resume record exists).
func offer_resume() -> PanelFrame:
	var v := UiKit.vbox(16)
	var text := "Resume %s at checkpoint?" % Game.resume_level_name()
	var l := UiKit.body(text, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(480, 0)
	v.add_child(l)
	var row := UiKit.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var yes := UiKit.button("Resume", UiKit.ACCENT, 26, 200)
	yes.focus_mode = Control.FOCUS_ALL
	yes.pressed.connect(accept_resume)
	row.add_child(yes)
	var no := UiKit.button("Discard", UiKit.PANEL_LIGHT, 26, 200)
	no.focus_mode = Control.FOCUS_ALL
	no.pressed.connect(discard_resume)
	row.add_child(no)
	resume_prompt = open_panel("Resume?", v, 620.0, 300.0)
	resume_prompt.set_meta("text", text)
	resume_prompt.closed.connect(func() -> void: resume_prompt = null)
	yes.grab_focus.call_deferred()
	return resume_prompt


func has_resume_prompt() -> bool:
	return resume_prompt != null and is_instance_valid(resume_prompt)


## Resume: back into the level at the saved checkpoint (Game.resume_level).
func accept_resume() -> void:
	if has_resume_prompt():
		resume_prompt.close()
	Game.resume_level()


## Discard: the record is cleared and persisted.
func discard_resume() -> void:
	if has_resume_prompt():
		resume_prompt.close()
	Game.discard_resume()


func open_exit_prompt() -> PanelFrame:
	if is_web:
		return null
	var v := UiKit.vbox(16)
	v.add_child(UiKit.label("Leave the campfire?", 28, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UiKit.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var yes := UiKit.button("Exit", UiKit.DANGER, 26, 180)
	yes.focus_mode = Control.FOCUS_ALL
	yes.pressed.connect(exit_game)
	row.add_child(yes)
	var no := UiKit.button("Stay", UiKit.PANEL_LIGHT, 26, 180)
	no.focus_mode = Control.FOCUS_ALL
	no.pressed.connect(close_top)
	row.add_child(no)
	var f := open_panel("Exit?", v, 520.0, 260.0)
	f.set_meta("exit_prompt", true)
	return f


func exit_game() -> void:
	Game.persist()
	if not Game.under_test:
		get_tree().quit()


# --- dialogue ---------------------------------------------------------------------------------

func play_dialogue(id: String) -> void:
	var v: Variant = Db.dialogue().get(id, [])
	if not v is Array or (v as Array).is_empty():
		return
	var box := DialogueBox.new()
	add_child(box)
	_dialogues += 1
	set_overlay_focus(false)
	box.finished.connect(_on_dialogue_finished.bind(box))
	box.play(v)


func _on_dialogue_finished(box: DialogueBox) -> void:
	_dialogues = maxi(0, _dialogues - 1)
	box.queue_free()
	_focus_start()


func _dialogue_playing() -> bool:
	return _dialogues > 0


## Plays `id` the first time only (save.seen), persisted at once.
func _play_once(id: String) -> bool:
	var s := _save()
	if s == null or s.seen.has(id):
		return false
	s.seen[id] = true
	Game.persist()
	play_dialogue(id)
	return true


func _maybe_intro() -> void:
	played_intro = _play_once("intro")


func _dialogue_open() -> bool:
	return is_inside_tree() and not get_tree().get_nodes_in_group(DialogueBox.OPEN_GROUP).is_empty()


# --- input -----------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _stack.is_empty() or _dialogue_open():
		return
	var step := 0
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_LEFT, KEY_A:
				step = -1
			KEY_RIGHT, KEY_D:
				step = 1
	elif event is InputEventJoypadButton and event.is_pressed():
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_LEFT:
				step = -1
			JOY_BUTTON_DPAD_RIGHT:
				step = 1
	if step != 0:
		cycle_hero(step)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _dialogue_open():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		back()
		get_viewport().set_input_as_handled()
		return
	if not _stack.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var id := pick_at(mb.position)
			if id != "":
				activate(id)
				get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and not _dialogue_open():
		back()
