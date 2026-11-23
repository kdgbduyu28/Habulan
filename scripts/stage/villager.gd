class_name Villager
extends Area2D
## A tied-up villager. Shooting it (it sits on the enemy layer so hero shots land) or touching
## it frees it once. Origin = feet.

signal rescued(villager: Villager)

var freed := false

var _art: _Art
var _t := 0.0


class _Art extends Node2D:
	var freed := false
	var t := 0.0

	func _draw() -> void:
		PlaceholderArt.draw_villager(self, freed, t)


func _ready() -> void:
	collision_layer = 1 << 2   # enemy layer: hero shots overlap it
	collision_mask = 1 << 1    # hero touching it
	monitorable = true
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(64, 96)
	cs.shape = shape
	cs.position = Vector2(0, -48)
	add_child(cs)
	_art = _Art.new()
	add_child(_art)
	body_entered.connect(_on_body)


## Shot damage frees it (same signature as Enemy.hit).
func hit(_amount: int = 0, _tags_bonus: Dictionary = {}) -> void:
	free_up()


func free_up() -> void:
	if freed:
		return
	freed = true
	_art.freed = true
	set_deferred("monitoring", false)
	set_deferred("collision_layer", 0)
	rescued.emit(self)
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)


func _on_body(body: Node) -> void:
	if body is Hero and not (body as Hero).dead:
		free_up()


func _process(delta: float) -> void:
	if freed:
		_t += delta
		_art.t = _t
		_art.queue_redraw()
