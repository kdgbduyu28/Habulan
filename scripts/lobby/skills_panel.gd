class_name SkillsPanel
extends VBoxContainer
## The active hero's three abilities: icon, name, what the rank gives, five rank pips and a
## "+" button while skill points remain.

signal changed

const ABILITY_LABELS := {"shoot": "Attack", "skill": "Skill", "special": "Special"}

var _hero_id := ""
var _body: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_body = UiKit.vbox(10)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_body)
	_refresh()


## One-line summary of an ability at a rank (cooldown, charges or damage).
static func describe(ability: String, def: Dictionary, rank: int) -> String:
	var mult := HeroStats.ability_mult(rank)
	match ability:
		"skill":
			return "Cooldown %ss. Damage x%.1f." % [str(def.get("cd", "?")), mult]
		"special":
			return "Holds %d charges. Damage x%.1f." % [HeroStats.special_max(rank), mult]
	return "Fires every %ss. Damage x%.1f." % [str(def.get("interval", "?")), mult]


func _refresh() -> void:
	var focus_idx := UiKit.focus_index(self)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_hero_id = Game.save.active_hero
	var hero := Game.save.roster.hero(_hero_id)
	var def := Db.hero_def(_hero_id)
	var head := UiKit.hbox(12)
	_body.add_child(head)
	head.add_child(LobbyArt.face_control(_hero_id, 72))
	var who := UiKit.vbox(2)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	who.add_child(UiKit.label("%s  Lv. %d" % [hero.display_name(), hero.level], 28, LobbyMath.hero_color(_hero_id).lightened(0.3)))
	var pts := hero.skill_points()
	who.add_child(UiKit.label("Skill points: %d" % pts, 22, UiKit.ACCENT if pts > 0 else UiKit.MUTED))
	if hero.level < XpCurve.LEVEL_CAP:
		who.add_child(UiKit.label("XP %d / %d  (a point per level)" % [hero.xp, XpCurve.xp_to_next(hero.level)], 17, UiKit.MUTED))
	var abilities: Dictionary = def.get("abilities", {})
	for a in HeroState.ABILITIES:
		_body.add_child(_row(hero, a, abilities.get(a, {})))
	UiKit.restore_focus(self, focus_idx)


func _row(hero: HeroState, ability: String, adef: Dictionary) -> Control:
	var rank := int(hero.ranks[ability])
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 14, 12)
	var row := UiKit.hbox(14)
	p.add_child(row)
	var icon := LobbyArt.ability_icon(_hero_id, ability)
	if icon != null:
		var pic := TextureRect.new()
		pic.texture = icon
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(72, 72)
		row.add_child(pic)
	else:
		row.add_child(UiKit.portrait(_hero_id, 72))
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	info.add_child(UiKit.label("%s: %s" % [ABILITY_LABELS[ability], str(adef.get("name", ability))], 24, UiKit.TEXT))
	info.add_child(UiKit.body(describe(ability, adef, rank), 18, UiKit.MUTED))
	row.add_child(_Pips.make(rank))
	var plus := UiKit.button("+", UiKit.ACCENT, 30, 72)
	plus.focus_mode = Control.FOCUS_ALL
	plus.visible = hero.skill_points() > 0 and rank < HeroState.MAX_RANK
	plus.pressed.connect(func(): _rank_up(ability))
	row.add_child(plus)
	if rank >= HeroState.MAX_RANK:
		row.add_child(UiKit.label("MAX", 20, UiKit.OK))
	return p


func _rank_up(ability: String) -> void:
	if Game.save.roster.hero(_hero_id).rank_up(ability):
		Audio.sfx("oneup")
		Game.persist()
		changed.emit()
		_refresh()
	else:
		Audio.sfx("error")


## Five rank pips, filled up to the rank.
class _Pips extends Control:
	var rank := 1

	static func make(r: int) -> _Pips:
		var p := _Pips.new()
		p.rank = r
		p.custom_minimum_size = Vector2(150, 36)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return p

	func _draw() -> void:
		for i in HeroState.MAX_RANK:
			var c := Vector2(14.0 + i * 30.0, size.y * 0.5)
			draw_circle(c, 11.0, Color(0, 0, 0, 0.5))
			draw_circle(c, 8.5, UiKit.ACCENT if i < rank else Color(1, 1, 1, 0.12))
