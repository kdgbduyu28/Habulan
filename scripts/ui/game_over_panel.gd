class_name GameOverPanel
extends CanvasLayer
## Shown when the last life is lost. Continue costs coins (run coins first, then the wallet),
## Restart reloads the stage with a fresh run, Quit goes back to the lobby.

signal continue_pressed
signal restart_pressed
signal quit_pressed

var cost := 50
var can_afford := false
var available := 0


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "GameOverPanel"


## Call before adding to the tree.
func configure(p_cost: int, p_can_afford: bool, p_available: int) -> GameOverPanel:
	cost = p_cost
	can_afford = p_can_afford
	available = p_available
	return self


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UiKit.dimmer(0.75))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, 20, 28)
	center.add_child(panel)
	var v := UiKit.vbox(14)
	v.custom_minimum_size = Vector2(380, 0)
	panel.add_child(v)
	v.add_child(UiKit.label("GAME OVER", 52, UiKit.DANGER, HORIZONTAL_ALIGNMENT_CENTER))
	var info := "Continue with 3 lives for %d coins.\nYou have %d." % [cost, available]
	if not can_afford:
		info = "Not enough coins to continue (%d needed, you have %d)." % [cost, available]
	v.add_child(UiKit.body(info, 22, UiKit.MUTED))
	var cont := UiKit.button("Continue  (%d coins)" % cost, UiKit.ACCENT, 26)
	cont.disabled = not can_afford
	cont.pressed.connect(func(): continue_pressed.emit())
	v.add_child(cont)
	var restart := UiKit.button("Restart stage", UiKit.PANEL_LIGHT, 24)
	restart.pressed.connect(func(): restart_pressed.emit())
	v.add_child(restart)
	var quit := UiKit.button("Quit to lobby", UiKit.DANGER, 24)
	quit.pressed.connect(func(): quit_pressed.emit())
	v.add_child(quit)
	for b in [cont, restart, quit]:
		b.focus_mode = Control.FOCUS_ALL
	(cont if can_afford else restart).grab_focus.call_deferred()
