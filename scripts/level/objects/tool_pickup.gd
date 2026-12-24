class_name ToolPickup
extends Node3D
## A piece of a puzzle picked up on touch (marker `tool`: `look` "adze" | "saw" | "awl" |
## "crystal" | "rope" | "planks" | "pulley" | "weight", `name`): a source that stays on for the run. Level remembers it for a resumed run.

signal active_changed(on: bool)

const RADIUS := 0.9
const STEEL := Color("#c8ccd4")
const WOOD := Color("#8a6442")

var marker_id := ""
var display_name := ""
var look := "crystal"

var _active := false
var _spin: Node3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	look = str(m.get("look", "crystal"))
	display_name = str(m.get("name", look.capitalize()))
	add_to_group("tool")
	_spin = Node3D.new()
	_spin.position.y = 0.7
	add_child(_spin)
	var pen := MeshPen.new()
	match look:
		"adze":
			pen.box(Vector3(0, 0, 0), Vector3(0.1, 0.9, 0.1), WOOD)
			pen.box(Vector3(0.18, 0.4, 0), Vector3(0.46, 0.14, 0.18), STEEL)
		"saw":
			pen.box(Vector3(0, 0.05, 0), Vector3(0.9, 0.24, 0.04), STEEL)
			for i in 7:
				pen.box(Vector3(-0.4 + 0.13 * float(i), -0.1, 0), Vector3(0.08, 0.08, 0.03), STEEL.darkened(0.25), Basis(Vector3(0, 0, 1), 0.78))
			pen.box(Vector3(0.52, 0.05, 0), Vector3(0.2, 0.34, 0.1), WOOD)
		"awl":
			pen.box(Vector3(0, 0.3, 0), Vector3(0.2, 0.34, 0.2), WOOD)
			pen.tube([Vector3(0, 0.15, 0), Vector3(0, -0.5, 0)], 0.06, 0.01, 6, STEEL)
		"rope":
			for i in 4:
				for k in 10:
					var a := TAU * float(k) / 10.0
					pen.box(Vector3(cos(a) * 0.34, -0.2 + 0.13 * float(i), sin(a) * 0.34), Vector3(0.14, 0.12, 0.24), Color("#d8b77a").darkened(0.1 * float(i % 2)), Basis(Vector3.UP, -a))
		"planks":
			for i in 3:
				pen.box(Vector3(0, -0.2 + 0.17 * float(i), 0), Vector3(1.1, 0.13, 0.3), WOOD.lightened(0.1 * float(i % 2)), Basis(Vector3.UP, 0.3 * float(i)))
		"pulley":
			BurrowLook.gear(pen, Vector3.ZERO, 0.36, 0.2, 10, WOOD, Basis(Vector3.RIGHT, PI * 0.5))
			pen.tube([Vector3(0, 0.3, 0), Vector3(0, 0.75, 0)], 0.05, 0.05, 5, STEEL)
		"weight":
			pen.box(Vector3(0, -0.05, 0), Vector3(0.7, 0.6, 0.7), Color("#8d8a86"))
			pen.box(Vector3(0, 0.32, 0), Vector3(0.24, 0.2, 0.24), STEEL)
		_:
			BurrowLook.crystal(pen, Vector3(0, -0.4, 0), Vector3.UP, 1.0, 0.24)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.6))
	_spin.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color("#b98cff") if look == "crystal" else Color("#ffce6a")
	light.omni_range = 4.0
	light.light_energy = 0.9
	light.position.y = 0.8
	add_child(light)


func is_active() -> bool:
	return _active


## Already carried (a resumed run).
func set_taken() -> void:
	_active = true
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_spin.rotation.y += 1.8 * delta
	var hero := Hero.current(get_tree())
	if not _active and hero != null and hero.state != Hero.State.DEAD \
			and hero.global_position.distance_to(global_position) <= RADIUS:
		collect()


func collect() -> void:
	if _active:
		return
	set_taken()
	active_changed.emit(true)
	var level := get_tree().get_first_node_in_group("level") if is_inside_tree() else null
	if level != null and level.has_method("collect_tool"):
		level.call("collect_tool", self)
