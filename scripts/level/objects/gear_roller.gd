class_name GearRoller
extends Node3D
## A big cog that rolls between its cell and `to` (marker `roller`: `to`, `speed` m/s) and hurts
## whoever it touches. The Duwende King sends loose ones too (roll_out).

const RADIUS := 0.8
const DAMAGE_Q := 2
const REST := 0.5

var marker_id := ""
var speed := 3.5
var a := Vector3.ZERO
var b := Vector3.ZERO
## A loose gear rolls once and is gone.
var once := false

var _dir := 1.0
var _s := 0.0
var _rest := 0.0
var _wheel: Node3D = null
var _groove: MeshInstance3D = null


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	speed = float(m.get("speed", 3.5))
	var at := LayoutValidator.cell_of(m)
	var to := LayoutValidator.to_cell(m)
	var y := float(LevelBuilder.floor_height(l.cell_at(at.x, at.y)))
	_make(l.world_pos(at.x, at.y, y), l.world_pos(to.x, to.y, y))


## A loose gear from `from` to `to`, gone when it gets there. Positions are in the level.
static func roll_out(from: Vector3, to: Vector3, p_speed: float) -> GearRoller:
	var g := GearRoller.new()
	g.once = true
	g.speed = p_speed
	g._make(from, to)
	g.position = from
	return g


func _make(from: Vector3, to: Vector3) -> void:
	a = from
	b = to
	add_to_group("roller")
	_wheel = Node3D.new()
	_wheel.position.y = RADIUS
	_wheel.rotation.y = atan2(b.x - a.x, b.z - a.z)
	add_child(_wheel)
	var pen := MeshPen.new()
	BurrowLook.gear(pen, Vector3.ZERO, RADIUS, 0.45, 11, Color("#b07a3a"), Basis(Vector3(0, 0, 1), PI * 0.5))
	var mi := MeshInstance3D.new()
	mi.name = "Cog"
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	_wheel.add_child(mi)
	if not once:  # the worn groove it runs in
		var mid := (b - a) * 0.5
		var groove := LevelBuilder.box_mesh(Vector3(0.5, 0.02, a.distance_to(b) + 1.0), mid + Vector3.UP * 0.075, Color("#2a201c"))
		groove.rotation.y = _wheel.rotation.y
		groove.name = "Groove"
		_groove = groove
		add_child(groove)


func _physics_process(delta: float) -> void:
	var length := a.distance_to(b)
	if _rest > 0.0:
		_rest -= delta
	elif length > 0.01:
		var step := speed * delta * _dir
		_s = clampf(_s + step, 0.0, length)
		(_wheel.get_child(0) as Node3D).rotation.x += step / RADIUS
		if _s <= 0.0 or _s >= length:
			if once:
				queue_free()
				return
			_dir = -_dir
			_rest = REST
	var at := a.lerp(b, _s / maxf(length, 0.01))
	global_position = at
	if _groove != null:
		_groove.global_position = (a + b) * 0.5 + Vector3.UP * 0.075
	var hero := Hero.current(get_tree())
	if hero != null and touches(hero.global_position):
		hero.take_damage(DAMAGE_Q, at)


func touches(p: Vector3) -> bool:
	var d := p - global_position
	return d.y > -0.8 and d.y < RADIUS * 1.7 and Vector2(d.x, d.z).length() < RADIUS + 0.2
