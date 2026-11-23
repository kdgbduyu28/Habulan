class_name Pickup
extends Area2D
## A collectible: coin, food, special, crystal or a power-up (power_rapid / power_spread /
## power_heavy). The hero touching it emits `collected` once and frees it; the Stage applies
## the effect. Secret crystals carry the secret's id.

signal collected(pickup: Pickup)

const KINDS := ["coin", "food", "special", "crystal", "power_rapid", "power_spread", "power_heavy"]

var kind := "coin"
var secret_id := ""

var _art: Node2D
var _t := 0.0
var _taken := false
## false = a purely visual coin (boss / chest bursts, which are credited directly): not
## collectable, fades out after a moment.
var collectable := true


class _Art extends Node2D:
	var kind := "coin"

	func _draw() -> void:
		PlaceholderArt.draw_pickup(self, kind, 14.0 if kind == "coin" else 18.0)


## Spawns a pickup at a world position. `burst` is a pop offset it flies to (coin bursts).
static func spawn(parent: Node, p_kind: String, at: Vector2, p_secret := "",
		burst := Vector2.ZERO, p_collectable := true) -> Pickup:
	var p := Pickup.new()
	p.kind = p_kind
	p.collectable = p_collectable
	p.secret_id = p_secret
	parent.add_child(p)
	p.global_position = at
	if burst != Vector2.ZERO:
		var tw := p.create_tween()
		tw.tween_property(p, "global_position", at + burst, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return p


func _ready() -> void:
	collision_layer = 1 << 5   # pickup
	collision_mask = 1 << 1    # hero
	monitorable = false
	z_index = 1
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 26.0
	cs.shape = shape
	add_child(cs)
	_art = _Art.new()
	_art.kind = kind
	add_child(_art)
	_t = randf() * TAU
	if collectable:
		body_entered.connect(_on_body)
	else:
		monitoring = false
		var fade := create_tween()
		fade.tween_interval(0.5)
		fade.tween_property(self, "modulate:a", 0.0, 0.4)
		fade.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += delta * 4.0
	_art.position.y = sin(_t) * 4.0


func _on_body(body: Node) -> void:
	if _taken or not (body is Hero) or (body as Hero).dead:
		return
	_taken = true
	collected.emit(self)
	queue_free()
