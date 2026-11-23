class_name ResultPanel
extends CanvasLayer
## Stage-clear summary: three stars animate in, then coins, XP, crystals, items, level-ups and
## completed quests (the dictionary from Game.finish_stage / StageResult.settle).

signal continue_pressed

const STAR_LABELS := ["Stage cleared", "No deaths", "All villagers freed"]

var result := {}
var stage_name := ""
var _done := false


class _Star extends Control:
	var on := false

	func _init() -> void:
		custom_minimum_size = Vector2(88, 88)
		pivot_offset = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var rr := 40.0 * (1.0 if i % 2 == 0 else 0.42)
			var a := -PI * 0.5 + TAU * float(i) / 10.0
			pts.append(Vector2(44, 46) + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, UiKit.ACCENT if on else Color(1, 1, 1, 0.12))
		if on:
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#fff1c0"), 3.0)


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "ResultPanel"


## Call before adding to the tree.
func configure(p_result: Dictionary, p_stage_name: String) -> ResultPanel:
	result = p_result
	stage_name = p_stage_name
	return self


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UiKit.dimmer(0.75))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 24)
	center.add_child(panel)
	var v := UiKit.vbox(10)
	v.custom_minimum_size = Vector2(520, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("STAGE CLEAR", 48, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	if stage_name != "":
		v.add_child(UiKit.label(stage_name, 24, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var stars: Array = result.get("stars", [false, false, false])
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 14)
	v.add_child(star_row)
	var star_nodes: Array[_Star] = []
	for i in 3:
		var s := _Star.new()
		star_row.add_child(s)
		star_nodes.append(s)
	for i in 3:
		var lit := bool(stars[i]) if i < stars.size() else false
		var row := UiKit.label("%s %s" % ["*" if lit else "-", STAR_LABELS[i]], 20,
			UiKit.TEXT if lit else UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(row)

	v.add_child(HSeparator.new())
	_line(v, "Coins", "+%d" % int(result.get("coins", 0)))
	_line(v, "XP", "+%d" % int(result.get("xp", 0)))
	var lv := int(result.get("levels_gained", 0))
	if lv > 0:
		_line(v, "Level up!", "+%d" % lv, UiKit.OK)
	var crystals := int(result.get("crystals", 0))
	if crystals > 0:
		_line(v, "Crystals", "+%d" % crystals, Color("#59d6ff"))
	for it in result.get("items", []):
		if it != null and it.has_method("display_name"):
			_line(v, "Found", str(it.display_name()), it.color())
	var quests := Db.quests()
	for q in result.get("quests_completed", []):
		var title := str(quests.get(str(q), {}).get("title", q))
		_line(v, "Quest done", title, UiKit.OK)

	var cont := UiKit.button("Continue", UiKit.ACCENT, 28)
	cont.pressed.connect(func():
		if not _done:
			_done = true
			continue_pressed.emit())
	v.add_child(cont)
	cont.focus_mode = Control.FOCUS_ALL
	cont.grab_focus.call_deferred()

	# Stars pop in one after another (the tree is paused; this node keeps running).
	var tw := create_tween()
	for i in 3:
		if i < stars.size() and bool(stars[i]):
			var node := star_nodes[i]
			tw.tween_callback(func():
				node.on = true
				node.scale = Vector2(1.7, 1.7)
				node.queue_redraw()
				Audio.sfx("ui_confirm"))
			tw.tween_property(node, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)\
				.set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.15)


func _line(parent: Control, left: String, right: String, color := UiKit.TEXT) -> void:
	var row := UiKit.hbox(8)
	var l := UiKit.label(left, 24, UiKit.MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UiKit.label(right, 26, color, HORIZONTAL_ALIGNMENT_RIGHT))
	parent.add_child(row)
