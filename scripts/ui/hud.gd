class_name Hud
extends CanvasLayer
## In-stage HUD. Top-left: hero chip, HP bar, lives, power-up. Top-centre: coins (+ crystals).
## Top-right: pause. Ability chips sit on the touch Skill / Special buttons (cooldown sweep,
## Special count). Boss bar at the bottom while a boss lives.
##
## Boss API (Task 12): show_boss(name, max_hp), set_boss_hp(hp), hide_boss().
## Also: banner(text) for big centre text, show_go() for the "GO" arrow, pop(text) for a small
## floating note by the coin counter (the "1UP" pop).

signal pause_pressed

## Centre of each chip as an offset from the bottom-right corner; keep in step with
## TouchControls._layout (skill 290,250 / special 120,340).
const CHIP_OFFSETS := {"skill": Vector2(290, 250), "special": Vector2(120, 340)}
const CHIP_SIZE := 100.0

var run: RunState
var hero: Hero
var kit: HeroKit

var _root: Control
var _hp_bar: ProgressBar
var _hp_label: Label
var _lives_label: Label
var _coin_label: Label
var _crystal_box: Control
var _crystal_label: Label
var _power_label: Label
var _boss_box: Control
var _boss_name: Label
var _boss_bar: ProgressBar
var _chips := {}
var _banner: Label
var _go: Label
var _last_coins := -1
var _last_lives := -1
var _last_crystals := -1
var _go_t := 0.0


class _Icon extends Control:
	var kind := "coin"

	func _init(p_kind: String = "coin") -> void:
		kind = p_kind
		custom_minimum_size = Vector2(34, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(17, 17)
		if kind == "heart":
			draw_circle(c + Vector2(-6, -3), 7.5, UiKit.DANGER)
			draw_circle(c + Vector2(6, -3), 7.5, UiKit.DANGER)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-13, 0), c + Vector2(13, 0), c + Vector2(0, 14)]), UiKit.DANGER)
		else:
			draw_set_transform(c, 0.0, Vector2.ONE * (1.0 if kind == "coin" else 0.9))
			PlaceholderArt.draw_pickup(self, kind, 14.0)


class _Chip extends Control:
	var hero_id := ""
	var slot := "skill"
	var letter := "?"
	var tint := UiKit.ACCENT
	var left := 0.0
	var total := 0.0
	var count := -1
	var tex: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(Hud.CHIP_SIZE, Hud.CHIP_SIZE)
		custom_minimum_size = size

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.4
		var dim := count == 0
		draw_circle(c, r + 3.0, Color(0, 0, 0, 0.55))
		if tex != null:
			draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false,
				Color(1, 1, 1, 0.45 if dim else 1.0))
		else:
			draw_circle(c, r, Color(tint, 0.4 if dim else 0.95))
			var f := UiKit.font()
			if f != null:
				var fs := int(r * 1.1)
				var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), letter,
					HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#1b1214"))
		draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.7), 3.0)
		if left > 0.0 and total > 0.0:
			var pts := PackedVector2Array([c])
			var frac := clampf(left / total, 0.0, 1.0)
			var steps := maxi(int(32.0 * frac), 2)
			for i in steps + 1:
				var a := -PI * 0.5 + TAU * frac * float(i) / float(steps)
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
			var f2 := UiKit.font()
			if f2 != null:
				var t := "%.1f" % left
				var w2 := f2.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				draw_string(f2, c + Vector2(-w2 * 0.5, 8.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
					Color.WHITE)
		if count >= 0:
			var bc := Vector2(size.x - 16.0, 16.0)
			draw_circle(bc, 15.0, UiKit.BG)
			draw_arc(bc, 15.0, 0.0, TAU, 20, UiKit.ACCENT, 2.0)
			var f3 := UiKit.font()
			if f3 != null:
				var t3 := str(count)
				var w3 := f3.get_string_size(t3, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
				draw_string(f3, bc + Vector2(-w3 * 0.5, 7.0), t3, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
					UiKit.TEXT)


func _init() -> void:
	layer = 12
	name = "Hud"


## Binds the HUD to the stage's hero, kit and run, and builds the widgets.
func setup(p_run: RunState, p_hero: Hero) -> void:
	run = p_run
	hero = p_hero
	kit = p_hero.kit as HeroKit
	_build()
	hero.hp_changed.connect(_on_hp)
	_on_hp(hero.hp, hero.max_hp)
	if kit != null:
		kit.special_changed.connect(_on_special)
		kit.cooldown_changed.connect(_on_cooldown)
		kit.power_changed.connect(_on_power)
		_on_special(kit.specials_left)
		_on_cooldown(0.0, 0.0)
	_refresh(true)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top-left: hero chip, HP bar, lives, power-up
	var tl := MarginContainer.new()
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top"]:
		tl.add_theme_constant_override("margin_" + side, 16)
	_root.add_child(tl)
	var tl_row := UiKit.hbox(10)
	tl.add_child(tl_row)
	tl_row.add_child(UiKit.portrait(run.hero_id, 64))
	var col := UiKit.vbox(2)
	tl_row.add_child(col)
	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(280, 26)
	hp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hp_wrap)
	_hp_bar = UiKit.bar(UiKit.OK, 26)
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_wrap.add_child(_hp_bar)
	_hp_label = UiKit.label("", 18, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_wrap.add_child(_hp_label)
	var lives_row := UiKit.hbox(4)
	col.add_child(lives_row)
	lives_row.add_child(_Icon.new("heart"))
	_lives_label = UiKit.label("x3", 26)
	lives_row.add_child(_lives_label)
	_power_label = UiKit.label("", 18, UiKit.ACCENT)
	lives_row.add_child(_power_label)

	# Top-centre: coins and crystals
	var tc := MarginContainer.new()
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_theme_constant_override("margin_top", 16)
	_root.add_child(tc)
	tc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	tc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var tc_row := UiKit.hbox(18)
	tc.add_child(tc_row)
	var coin_row := UiKit.hbox(4)
	tc_row.add_child(coin_row)
	coin_row.add_child(_Icon.new("coin"))
	_coin_label = UiKit.label("0", 28)
	coin_row.add_child(_coin_label)
	var cr := UiKit.hbox(4)
	_crystal_box = cr
	cr.add_child(_Icon.new("crystal"))
	_crystal_label = UiKit.label("0", 28)
	cr.add_child(_crystal_label)
	cr.visible = false
	tc_row.add_child(cr)

	# Top-right: pause
	var pb := UiKit.button("II", UiKit.PANEL_LIGHT, 28, 64)
	pb.custom_minimum_size = Vector2(64, 64)
	pb.pressed.connect(func(): pause_pressed.emit())
	_root.add_child(pb)
	pb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)

	# Ability chips over the touch buttons
	for slot in CHIP_OFFSETS:
		var chip := _Chip.new()
		chip.hero_id = run.hero_id
		chip.slot = slot
		var def: Dictionary = Db.hero_def(run.hero_id).get("abilities", {}).get(slot, {})
		chip.letter = str(def.get("name", slot.capitalize())).substr(0, 1)
		chip.tint = Db.hex_color(Db.hero_def(run.hero_id).get("portrait_color", "#e0a54a")).lightened(0.2)
		var path := "res://assets/sprites/icons/%s_%s.png" % [run.hero_id, slot]
		if ResourceLoader.exists(path):
			chip.tex = load(path) as Texture2D
		_chips[slot] = chip
		_root.add_child(chip)
	_root.resized.connect(_layout_chips)
	_layout_chips()

	# Boss bar
	var bb := UiKit.panel(UiKit.PANEL, 14, 10)
	bb.custom_minimum_size = Vector2(480, 0)
	_boss_box = bb
	bb.visible = false
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bb)
	bb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	bb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var bv := UiKit.vbox(2)
	bb.add_child(bv)
	_boss_name = UiKit.label("", 22, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boss_name)
	_boss_bar = UiKit.bar(UiKit.DANGER, 20)
	bv.add_child(_boss_bar)

	# Banner and GO arrow
	_banner = UiKit.label("", 64, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	_root.add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 150.0
	_banner.offset_bottom = 240.0
	_go = UiKit.label("GO >", 56, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	_go.visible = false
	_root.add_child(_go)
	_go.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40)
	_go.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _layout_chips() -> void:
	var s := _root.size
	for slot in _chips:
		var chip: Control = _chips[slot]
		chip.position = s - (CHIP_OFFSETS[slot] as Vector2) - chip.size * 0.5


func _process(delta: float) -> void:
	_refresh(false)
	if _go.visible:
		_go_t -= delta
		_go.modulate.a = 0.55 + 0.45 * sin(_go_t * 10.0)
		if _go_t <= 0.0:
			_go.visible = false


func _refresh(force: bool) -> void:
	if run == null:
		return
	if force or run.coins != _last_coins:
		_last_coins = run.coins
		_coin_label.text = str(run.coins)
	if force or run.lives != _last_lives:
		_last_lives = run.lives
		_lives_label.text = "x%d" % run.lives
	if force or run.crystals != _last_crystals:
		_last_crystals = run.crystals
		_crystal_label.text = str(run.crystals)
		_crystal_box.visible = run.crystals > 0


func _on_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "%d / %d" % [ceili(hp), ceili(max_hp)]


func _on_special(n: int) -> void:
	var chip: _Chip = _chips["special"]
	chip.count = n
	chip.queue_redraw()


func _on_cooldown(left: float, total: float) -> void:
	var chip: _Chip = _chips["skill"]
	chip.left = left
	chip.total = total
	chip.queue_redraw()


func _on_power(kind: String, shots: int) -> void:
	if kind == "" or shots <= 0:
		_power_label.text = ""
		return
	_power_label.text = "  %s %d" % [kind.trim_prefix("power_").to_upper(), shots]


# --- public API ----------------------------------------------------------------------------

func show_boss(boss_name: String, max_hp: int) -> void:
	_boss_name.text = boss_name
	_boss_bar.max_value = maxi(max_hp, 1)
	_boss_bar.value = max_hp
	_boss_box.visible = true


func set_boss_hp(hp: int) -> void:
	_boss_bar.value = clampi(hp, 0, int(_boss_bar.max_value))


func hide_boss() -> void:
	_boss_box.visible = false


## Big centred text that fades out after ~2 s.
func banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


## Flashing "GO >" after an arena is cleared.
func show_go() -> void:
	_go.visible = true
	_go_t = 3.0


## A small note that floats up beside the coin counter ("1UP").
func pop(text: String) -> void:
	var l := UiKit.label(text, 30, UiKit.OK)
	_root.add_child(l)
	l.position = Vector2(_root.size.x * 0.5 + 90.0, 60.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", 20.0, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)
