class_name Checkpoint
extends Node2D
## A lantern that lights when the hero walks past it. Polls the hero's x so a fast dash or a
## jump can't skip it. Origin = base of the post.

signal reached(x: float)

var lit := false
var hero: Node2D


class _Art extends Node2D:
	var lit := false

	func _draw() -> void:
		PlaceholderArt.draw_lantern(self, lit)


var _art: _Art


func _ready() -> void:
	_art = _Art.new()
	add_child(_art)


func _physics_process(_delta: float) -> void:
	if lit or hero == null or not is_instance_valid(hero):
		return
	if hero.global_position.x >= global_position.x:
		light()


func light() -> void:
	if lit:
		return
	lit = true
	_art.lit = true
	_art.queue_redraw()
	reached.emit(global_position.x)
