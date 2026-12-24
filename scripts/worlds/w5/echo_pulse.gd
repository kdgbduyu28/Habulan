class_name EchoPulse
extends Node3D
## What the Echo Bell adds to the lantern button: a ring of light runs out from the hero, and
## every spirit it passes stands still for HOLD seconds. Bosses only hear it (`on_echo`).

const ITEM := "echo_bell"
const REACH := 8.0
const TIME := 0.6
const HOLD := 2.2
## Brains that are spirits wherever they live; a kind can also say `"spirit": true`.
const SPIRITS: PackedStringArray = ["ranged", "decoy", "wind", "shade", "wraith", "mirror_double"]

var _r := 0.5
var _met: Dictionary = {}
var _held: Array = []
var _left := HOLD
var _ring: MeshInstance3D = null


static func is_spirit(e: Enemy) -> bool:
	var def := Db.enemy(e.kind)
	return bool(def.get("spirit", false)) or SPIRITS.has(str(def.get("brain", "")))


static func ring_out(parent: Node, at: Vector3) -> EchoPulse:
	var p := EchoPulse.new()
	parent.add_child(p)
	p.global_position = at + Vector3.UP * 0.3
	Audio.sfx("echo_bell", 1.0, 2.0)
	return p


func _ready() -> void:
	_ring = EchoBellPost._glow_mesh(EchoBellPost._torus(), EchoBellPost.LIT)
	_ring.visible = true
	add_child(_ring)


func _physics_process(delta: float) -> void:
	_r = minf(REACH, _r + REACH / TIME * delta)
	_ring.scale = Vector3(_r, 1.5, _r)
	_ring.visible = _r < REACH
	if _r < REACH:
		for e in get_tree().get_nodes_in_group("enemies"):
			if _met.has(e) or not e is Enemy or (e as Enemy).global_position.distance_to(global_position) > _r:
				continue
			_met[e] = true
			if e.has_method("on_echo"):
				e.call("on_echo")
			elif is_spirit(e):
				_held.append(e)
				Feedback.flash_white(e)
		return
	_left -= delta
	for e in _held:
		if is_instance_valid(e) and (e as Enemy).is_alive() and (e as Enemy).state() != "stagger":
			(e as Enemy).force_state("stagger")
	if _left <= 0.0:
		queue_free()
