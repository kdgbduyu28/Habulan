class_name HeroCard
extends PanelContainer
## The lobby's bottom-left hero card: a colour band, portrait, name, role, blurb and the names
## of the upgrades owned for that hero (its own and the shared ones).

var hero_id := ""
var _col: VBoxContainer


func _init() -> void:
	custom_minimum_size = Vector2(420, 0)
	add_theme_stylebox_override("panel", UiKit.box(Color(UiKit.PANEL, 0.92), 18, 2, Color(1, 1, 1, 0.08), 16))
	_col = UiKit.vbox(6)
	add_child(_col)


func show_hero(save: SaveGame, id: String) -> void:
	hero_id = id
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	var def := Db.hero_def(id)
	var colour := Db.hex_color(str(def.get("color", "#777777")))
	var band := ColorRect.new()
	band.color = colour
	band.custom_minimum_size = Vector2(0, 6)
	_col.add_child(band)
	var head := UiKit.hbox(12)
	_col.add_child(head)
	head.add_child(UiKit.portrait(id, 64))
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UiKit.label(str(def.get("name", id)), 28, colour.lightened(0.3)))
	names.add_child(UiKit.label(str(def.get("role", "")), 18, UiKit.MUTED))
	var blurb := UiKit.body(str(def.get("blurb", "")), 17)
	blurb.custom_minimum_size = Vector2(380, 0)
	_col.add_child(blurb)
	var owned := owned_upgrade_names(save, id)
	var line := "Upgrades: " + (", ".join(owned) if not owned.is_empty() else "none yet")
	var up := UiKit.body(line, 16, UiKit.ACCENT if not owned.is_empty() else UiKit.MUTED)
	up.custom_minimum_size = Vector2(380, 0)
	_col.add_child(up)


## Names of the owned upgrades whose effect reaches `id`, in shop order.
static func owned_upgrade_names(save: SaveGame, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	if save == null:
		return out
	for e in Db.upgrades():
		if not e is Dictionary:
			continue
		var d: Dictionary = e
		if Upgrades.owned(save, str(d.get("id", ""))) and Upgrades.applies_to(d, id):
			out.append(str(d.get("name", d.get("id", ""))))
	return out
