class_name PracticeYard
extends CanvasLayer
## The practice yard, from Skills > Moves in camp: a level of its own where nothing counts. It has two
## straw dummies (one swings back), a board that calls any enemy met so far, and a card with a move
## to try. Doing a move ticks it off for good (save.seen "did:<hero>:<move>"); the first time a hero
## has done them all there is a little gold. No finds, no kills, no resume record, no potions used;
## hearts come back by themselves, and a hero who falls stands up again with the yard empty.
##
## Level knows it by its id. The layout is not in data/levels on purpose, like camp's: the campaign,
## solver and tests list that folder.

const LEVEL := "yard"
const PRIZE := 100
const CARD_TOP := 98.0
const CARD_WIDTH := 640.0
## How long a tick stays before the next move is shown.
const TICK_TIME := 1.3
## Seconds without a scratch before the hearts fill up.
const HEAL_AFTER := 4.0
## Blows further apart than this start a new count.
const COUNT_GAP := 1.6
const DUMMY_AT := [8, 6]
const SPARRING_AT := [12, 7]
const SIGN_AT := [6, 9]
const FOES_AT := [[8, 2], [5, 3], [11, 3]]

const GRID := [
	"##################",
	"####..........####",
	"##..............##",
	"#................#",
	"#................#",
	"#................#",
	"#................#",
	"#................#",
	"#................#",
	"#................#",
	"##..............##",
	"###............###",
	"#######....#######",
	"########..########",
	"##################",
]

var level: Level = null
## The move on the card: an entry of data/moves.json, or {} when all are done.
var move: Dictionary = {}
var foes: Array[Enemy] = []
var dummies: Array[StrawDummy] = []
## The blows on the dummies since the last pause.
var blows := 0
var harm := 0
var _count_t := 0.0
var _tick_t := 0.0
var _unhurt := 0.0
var _foes_layer: CanvasLayer = null
var _card: PanelContainer
var _icon: TextureRect
var _name: Label
var _keys: Label
var _text: Label
var _tried: Label
var _count: Label
var _shown := ""


static func data() -> Dictionary:
	var markers := [
		{"id": "start", "type": "start", "at": [8, 11], "facing": 0},
		{"id": "exit", "type": "exit", "at": [8, 13]},
		{"id": "lamp_a", "type": "lantern", "lit": true, "at": [3, 4]},
		{"id": "lamp_b", "type": "lantern", "lit": true, "at": [14, 4]},
		{"id": "lamp_c", "type": "lantern", "lit": true, "at": [4, 10]},
		{"id": "lamp_d", "type": "lantern", "lit": true, "at": [13, 10]},
		{"id": "log_a", "type": "log", "at": [15, 9]},
		{"id": "rock_a", "type": "rock", "at": [2, 7]},
		{"id": "rock_b", "type": "rock", "at": [15, 5]},
	]
	return {
		"id": LEVEL, "name": "Practice yard", "cell": 2.0, "kill_y": -10.0, "theme": "forest", "mood": "dusk",
		"seed": 1410, "extras_required": false, "objective": "Practise as long as you like",
		"legend": {"#": {"piece": "wall"}, ".": {"piece": "floor"}}, "grid": GRID, "markers": markers, "links": [],
	}


# --- what has been done -------------------------------------------------------------------------

static func key(hero_id: String, id: String) -> String:
	return "did:%s:%s" % [hero_id, id]


static func has_done(save: SaveGame, hero_id: String, id: String) -> bool:
	return save != null and save.seen.has(key(hero_id, id))


static func done_count(save: SaveGame, hero_id: String) -> int:
	var n := 0
	for m: Dictionary in MovesPanel.moves(hero_id):
		n += 1 if has_done(save, hero_id, str(m.id)) else 0
	return n


## Every enemy to call: the ones met so far, and always the forest imp.
static func known_foes(save: SaveGame) -> PackedStringArray:
	var out := PackedStringArray()
	for kind: String in Db.enemies():
		var brain := str(Db.enemy(kind).get("brain", "melee"))
		if LayoutValidator.is_boss(kind) or brain.begins_with("boss") or not Level.can_spawn(brain):
			continue
		if kind == "forest_imp" or (save != null and int(save.bestiary.get(kind, 0)) > 0):
			out.append(kind)
	return out


# --- setting up ----------------------------------------------------------------------------------

func setup(p_level: Level) -> void:
	name = "PracticeYard"
	layer = 12
	level = p_level
	dummies = [_add_dummy(DUMMY_AT, false), _add_dummy(SPARRING_AT, true)]
	var board := YardSign.new()
	board.setup({"id": "yard_sign", "name": "Call an enemy", "sign": true, "facing": 0})
	board.position = level._marker_pos({"at": SIGN_AT})
	level.world.get_node("Objects").add_child(board)
	level.hero.kit.move_done.connect(_on_move_done)
	level.hero.hurt.connect(func(_q: int) -> void: _unhurt = 0.0)
	_build_card()
	_next_move()


func _add_dummy(at: Array, spars: bool) -> StrawDummy:
	var d := StrawDummy.new()
	d.name = "Sparring" if spars else "Dummy"
	d.spars = spars
	d.setup("")
	d.target = level.hero
	d.position = level._marker_pos({"at": at}) + Vector3.UP * Level.SPAWN_LIFT
	d.rotation.y = PI  # toward the way in
	level._enemies.add_child(d)
	d.struck.connect(_on_struck)
	return d


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", UiKit.brush("gold", 40.0, 14.0))
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.offset_top = CARD_TOP
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	add_child(_card)
	var row := UiKit.hbox(14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(row)
	_icon = UiKit.icon_rect("star", 44)
	row.add_child(_icon)
	var col := UiKit.vbox(3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var top := UiKit.hbox(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_name = UiKit.label("", 23)
	top.add_child(_name)
	_keys = UiKit.label("", 21, UiKit.ACCENT)
	_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_keys)
	_tried = UiKit.label("", 18, UiKit.MUTED)
	top.add_child(_tried)
	_text = UiKit.body("", 18)
	col.add_child(_text)
	_count = UiKit.label("", 26, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_count.name = "Count"
	_count.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_count.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_count.offset_bottom = -22
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)


# --- the moves -----------------------------------------------------------------------------------

func _next_move() -> void:
	move = {}
	for m: Dictionary in MovesPanel.moves(level.hero.hero_id):
		if not has_done(Game.save, level.hero.hero_id, str(m.id)):
			move = m
			break
	_refresh()


func _on_move_done(id: String) -> void:
	var hero_id := level.hero.hero_id
	if has_done(Game.save, hero_id, id):
		return
	var m := {}
	for x: Dictionary in MovesPanel.moves(hero_id):
		if str(x.id) == id:
			m = x
	if m.is_empty():
		return
	Game.save.seen[key(hero_id, id)] = true
	Audio.sfx("pickup")
	if done_count(Game.save, hero_id) == MovesPanel.moves(hero_id).size() and not has_done(Game.save, hero_id, "all"):
		Game.save.seen[key(hero_id, "all")] = true
		Game.save.wallet.add("gold", PRIZE)
		Audio.sfx("quest_done")
		level.hud.toast("Every move tried: +%d gold" % PRIZE, 4.0)
	Game.persist()
	move = m
	_tick_t = TICK_TIME
	_refresh()


func _refresh() -> void:
	var hero_id := level.hero.hero_id
	var device := level.hud.device()
	var ticked := _tick_t > 0.0
	var state := "%s %s %s %d" % [move.get("id", ""), device, ticked, done_count(Game.save, hero_id)]
	if state == _shown:
		return
	_shown = state
	_icon.texture = UiKit.icon("check" if ticked or move.is_empty() else "star")
	_name.add_theme_color_override("font_color", UiKit.OK if ticked else UiKit.TEXT)
	_tried.text = "Tried %d of %d" % [done_count(Game.save, hero_id), MovesPanel.moves(hero_id).size()]
	if move.is_empty():
		_name.text = "You have tried every move"
		_keys.text = ""
		_text.text = "The board calls up any enemy you have beaten."
	else:
		_name.text = str(move.name)
		_keys.text = MovesPanel.keys(str(move.keys), device, level.button_labels())
		_text.text = str(move.text)
	_card.reset_size()


# --- the dummies -----------------------------------------------------------------------------------

func _on_struck(info: HitInfo) -> void:
	if _count_t <= 0.0:
		blows = 0
		harm = 0
	blows += 1
	harm += info.damage
	_count_t = COUNT_GAP
	_count.text = "%d blow%s   %d damage" % [blows, "" if blows == 1 else "s", harm]
	_count.modulate.a = 1.0


# --- the enemies ----------------------------------------------------------------------------------

func call_foes(kind: String, count: int) -> void:
	send_away()
	level.hero.vitals.refill()
	for i in mini(count, FOES_AT.size()):
		var e := level.spawn_enemy(kind, level._marker_pos({"at": FOES_AT[i]}) + Vector3.UP * Level.SPAWN_LIFT)
		foes.append(e)
		e.alert()


func send_away() -> void:
	level.lock_on.release()
	# Also what they called up themselves, and their shots and waves.
	for e in level._enemies.get_children():
		if not e is StrawDummy:
			e.queue_free()
	foes.clear()


func someone_there() -> bool:
	for e in level._enemies.get_children():
		if e is Enemy and not e is StrawDummy and (e as Enemy).is_alive() and not e.is_queued_for_deletion():
			return true
	return false


## The board, or the pause menu: who to call. The yard stands still meanwhile.
func open_foes() -> FoesPanel:
	if _foes_layer != null:
		return null
	if level.touch != null:
		level.touch.release_all()
	_foes_layer = CanvasLayer.new()
	_foes_layer.layer = 35
	_foes_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var p := FoesPanel.new()
	p.setup(known_foes(Game.save), someone_there())
	p.picked.connect(func(kind: String, count: int) -> void:
		close_foes()
		if kind == "":
			send_away()
		else:
			call_foes(kind, count))
	p.closed.connect(close_foes)
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var frame := PanelFrame.make("Call an enemy", p, view, 820.0, 580.0)
	frame.closed.connect(close_foes)
	_foes_layer.add_child(frame)
	level.add_child(_foes_layer)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	frame.close_button.grab_focus.call_deferred()
	return p


func close_foes() -> void:
	if _foes_layer == null:
		return
	_foes_layer.queue_free()
	_foes_layer = null
	level.resume()


## The hero fell and stands again: whoever did it is gone.
func hero_back() -> void:
	send_away()


func _physics_process(delta: float) -> void:
	if level == null or level.hero == null or not is_instance_valid(level.hero):
		return
	_unhurt += delta
	var v := level.hero.vitals
	if _unhurt >= HEAL_AFTER and not v.is_dead() and v.quarters < v.max_quarters:
		v.refill()
	if _count_t > 0.0:
		_count_t -= delta
	elif _count.modulate.a > 0.0:
		_count.modulate.a = maxf(0.0, _count.modulate.a - delta * 0.7)
	if _tick_t > 0.0:
		_tick_t -= delta
		if _tick_t <= 0.0:
			_next_move()
	_refresh()
	level.hud.toast_top = CARD_TOP + _card.size.y + 8.0
