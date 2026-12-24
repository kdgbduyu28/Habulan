class_name DragZone
extends Node3D
## A ring on the floor that weighs on the hero's feet while they stand in it: a bell wraith's toll
## or a drowned husk's puddle. It never hurts, and its edge is always drawn.

const GROW := 0.45

var reach := 4.5
var life := 3.0
## Share of the hero's speed it takes.
var drag := 0.45
var color := Color("#8ff2ff")

var _t := 0.0
var _rim: MeshInstance3D = null
var _disc: MeshInstance3D = null


static func drop(parent: Node, at: Vector3, p_reach: float, p_life: float, c: Color) -> DragZone:
	var z := DragZone.new()
	z.reach = p_reach
	z.life = p_life
	z.color = c
	parent.add_child(z)
	z.global_position = at
	return z


func _ready() -> void:
	add_to_group("drag_zone")
	_rim = EchoBellPost._glow_mesh(EchoBellPost._torus(), color)
	_rim.visible = true
	_rim.position.y = 0.1
	add_child(_rim)
	_disc = MeshInstance3D.new()
	_disc.mesh = GroundMark.disc()
	_disc.material_override = Flood._flat(color, 0.2)
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position.y = 0.07
	add_child(_disc)


func radius() -> float:
	return reach * clampf(_t / GROW, 0.05, 1.0) * clampf((life - _t) / 0.4, 0.0, 1.0)


func holds(p: Vector3) -> bool:
	var d := p - global_position
	return absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < radius()


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	var r := maxf(0.05, radius())
	_rim.scale = Vector3(r, 1.0, r)
	_disc.scale = Vector3(r, 1.0, r)
	var hero := Hero.current(get_tree())
	if hero != null and hero.is_on_floor() and holds(hero.global_position):
		hero.wind -= Vector3(hero.velocity.x, 0.0, hero.velocity.z) * drag
