class_name Chest
extends Area2D
## The reward-room chest. The hero touching it, or a hero shot hitting it, opens it once and
## emits `opened`. Layer 3 (enemy) so hero shots (which look for `hit`) reach it; it is not
## in group "enemy", so it never counts as a live enemy. Origin = base of the chest.

signal opened

var _open := false
var _t := 0.0


func _ready() -> void:
	collision_layer = 1 << 2
	collision_mask = 1 << 1
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(90, 70)
	cs.shape = shape
	cs.position = Vector2(0.0, -35.0)
	add_child(cs)
	body_entered.connect(_on_body)


## Hero shots call this.
func hit(_amount: int, _bonus: Dictionary = {}) -> void:
	_open_once()


func _on_body(body: Node) -> void:
	if body is Hero and not (body as Hero).dead:
		_open_once()


func _open_once() -> void:
	if _open:
		return
	_open = true
	queue_redraw()
	opened.emit()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	PlaceholderArt.draw_chest(self, _open)
	if not _open:
		draw_circle(Vector2(0, -90.0 + sin(_t * 4.0) * 5.0), 6.0, PlaceholderArt.GOLD)
