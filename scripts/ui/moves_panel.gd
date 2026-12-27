class_name MovesPanel
extends VBoxContainer
## Everything the hero can do, with the player's own buttons (data/moves.json), then the moves
## from the skill tree: lit when learned, dim when still to learn. Opened from the pause menu, and
## from Skills in camp, where it leads to the practice yard. A tick marks a move done there.

signal practise_requested(hero_id: String)

const PATH := "res://data/moves.json"
const KEYS_W := 300.0

var rows: Array[Control] = []
var practise_button: Button = null


## `device` is "touch", "pad" or "kbd"; `labels` are the hero's button labels.
func setup(hero_id: String, device: String, labels: Dictionary, save: SaveGame, in_camp := false) -> void:
	if in_camp:
		_add_practise(hero_id, save)
	var body := MenuKit.scroll_body(self)
	for m: Dictionary in moves(hero_id):
		_row(body, str(m.name), keys(str(m.keys), device, labels), str(m.text), true,
				PracticeYard.has_done(save, hero_id, str(m.id)))
	for s: Dictionary in skill_moves(hero_id):
		var has := save != null and Skills.learned(save, hero_id, str(s.id))
		_row(body, str(s.name), "Learned" if has else "Learn it in camp", str(s.text), has)


func _add_practise(hero_id: String, save: SaveGame) -> void:
	var bar := UiKit.hbox(14)
	add_child(bar)
	var note := UiKit.body("Tried %d of %d" % [PracticeYard.done_count(save, hero_id), moves(hero_id).size()], 22, UiKit.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(note)
	practise_button = UiKit.button("Practise", UiKit.ACCENT, 24, 200)
	practise_button.focus_mode = Control.FOCUS_ALL
	practise_button.pressed.connect(func() -> void: practise_requested.emit(hero_id))
	bar.add_child(practise_button)


## The Guard / Aim and Skill labels of a hero nobody is playing right now.
static func labels_of(hero_id: String) -> Dictionary:
	var kit: HeroKit = NeneKit.new() if hero_id == "nene" else (TeksKit.new() if hero_id == "teks" else TotoyKit.new())
	var out := kit.button_labels()
	kit.free()
	return out


static func moves(hero_id: String) -> Array:
	return (Db.load_json(PATH) as Dictionary).get(hero_id, [])


## The skills that give `hero_id` a new move.
static func skill_moves(hero_id: String) -> Array:
	var out := []
	for b: Dictionary in Skills.branches(hero_id):
		for s: Dictionary in b.get("skills", []):
			if bool(s.get("new_move", false)):
				out.append(s)
	return out


## Fills in the buttons: "{dodge}, {attack}" -> "Space, Mouse left".
static func keys(pattern: String, device: String, labels: Dictionary) -> String:
	var guard := str(labels.get("guard", "Guard"))
	var names := {}
	if device == "touch":
		names = {"attack": "Attack", "heavy": "Hold Attack", "dodge": "Dodge", "guard": guard,
				"skill": str(labels.get("skill", "Skill"))}
	else:
		# Aim and Cast are the aim button; Guard is its own.
		var actions := {"attack": "attack_light", "heavy": "attack_heavy", "dodge": "dodge",
				"guard": "guard" if guard == "Guard" else "aim", "skill": "skill"}
		for k: String in actions:
			names[k] = Tutorial.key_name(actions[k], device)
	return pattern.format(names)


func initial_focus() -> Control:
	if practise_button != null:
		return practise_button
	return rows[0] if not rows.is_empty() else null


func _row(body: Control, title: String, how: String, text: String, lit: bool, done := false) -> void:
	var h := MenuKit.row(body)
	var card := h.get_parent() as Control
	while card != null and not card is PanelContainer:
		card = card.get_parent() as Control
	card.focus_mode = Control.FOCUS_ALL  # so keys and pads can scroll the list
	card.focus_entered.connect(func() -> void: card.self_modulate = Color(1.35, 1.25, 1.1))
	card.focus_exited.connect(func() -> void: card.self_modulate = Color.WHITE)
	rows.append(card)
	var left := UiKit.vbox(2)
	left.custom_minimum_size.x = KEYS_W
	h.add_child(left)
	if done:
		left.add_child(MenuKit.chip("check", title, 24))
	else:
		left.add_child(UiKit.label(title, 24, UiKit.TEXT if lit else UiKit.MUTED))
	var k := UiKit.body(how, 20, UiKit.ACCENT if lit else UiKit.MUTED)
	left.add_child(k)
	var t := UiKit.body(text, 20, UiKit.TEXT if lit else UiKit.MUTED)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
