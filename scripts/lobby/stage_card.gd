class_name StageCard
extends Button
## One stage on the world map: its picture (assets/sprites/stages/<id>.png, else a flat card in
## the world's colour), id, name and stars; dimmed with a lock when it can't be played yet.

signal chosen(stage_id: String)

const CARD_SIZE := Vector2(100, 152)

var stage_key := ""
var playable := false


static func make(id: String, stage_name: String, boss: bool, state: LobbyMath.CardState,
		stars: int) -> StageCard:
	var c := StageCard.new()
	c.stage_key = id
	c.playable = LobbyMath.is_playable(state)
	c.custom_minimum_size = CARD_SIZE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "pressed", "disabled"]:
		c.add_theme_stylebox_override(s, empty)
	c.add_theme_stylebox_override("hover", UiKit.box(Color(1, 1, 1, 0.08), 12, 0, Color.TRANSPARENT, 0))
	c.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, 12, 3, UiKit.ACCENT, 0))
	var art := _CardArt.new()
	art.id = id
	art.stage_name = stage_name
	art.boss = boss
	art.state = state
	art.stars = stars
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(art)
	c.pressed.connect(c._on_pressed)
	return c


func _on_pressed() -> void:
	if playable:
		chosen.emit(stage_key)
	else:
		Audio.sfx("error")


class _CardArt extends Control:
	var id := ""
	var stage_name := ""
	var boss := false
	var state := LobbyMath.CardState.OPEN
	var stars := 0

	func _draw() -> void:
		var w := size.x
		var dim := 1.0 if LobbyMath.is_playable(state) or state == LobbyMath.CardState.LOCKED else 0.55
		var world_col := LobbyMath.world_color(Progress.world_of(id))
		var border := Color("#c0392b") if boss else Color(1, 1, 1, 0.18)
		if state == LobbyMath.CardState.OPEN:
			border = UiKit.ACCENT
		draw_style_box(UiKit.box(Color(0.1, 0.07, 0.08, 0.9), 12, 3, border, 0), Rect2(Vector2.ZERO, size))
		var pic := Rect2(5, 5, w - 10, 72)
		var tex := LobbyArt.stage_thumb(id)
		if tex != null:
			draw_texture_rect(tex, pic, false, Color(dim, dim, dim))
		else:
			draw_rect(pic, world_col.darkened(0.2) * Color(dim, dim, dim))
			draw_colored_polygon(PackedVector2Array([
				Vector2(pic.position.x, pic.end.y), Vector2(pic.position.x + w * 0.3, pic.position.y + 30),
				Vector2(pic.position.x + w * 0.5, pic.end.y - 14), Vector2(pic.position.x + w * 0.75, pic.position.y + 22),
				Vector2(pic.end.x, pic.end.y)]), world_col.darkened(0.45) * Color(dim, dim, dim))
			if boss:
				draw_set_transform(pic.get_center() + Vector2(0, 14))
				PlaceholderArt.draw_crown(self, 40.0)
				draw_set_transform(Vector2.ZERO)
		if state == LobbyMath.CardState.LOCKED or state == LobbyMath.CardState.COMING_SOON:
			draw_rect(pic, Color(0, 0, 0, 0.45))
			LobbyArt.draw_lock(self, pic.get_center(), 13.0)
		var font := UiKit.font() if UiKit.font() != null else ThemeDB.fallback_font
		draw_string(font, Vector2(8, 96), id, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 15, UiKit.ACCENT * Color(dim, dim, dim))
		draw_multiline_string(font, Vector2(8, 114), stage_name, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 14, 2,
				UiKit.TEXT * Color(dim, dim, dim))
		if state == LobbyMath.CardState.CLEARED:
			for i in 3:
				LobbyArt.draw_star(self, Vector2(w * 0.5 + (i - 1) * 24.0, size.y - 14.0), 9.0,
						Color("#ffd24a") if i < stars else Color(1, 1, 1, 0.18))
