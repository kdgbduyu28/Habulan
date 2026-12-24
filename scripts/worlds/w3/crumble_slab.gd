class_name CrumbleSlab
extends Node3D
## Cracked rock over a drop (marker `crumble`: `cells`, `h`). It holds until someone has stood on
## it for HOLD seconds, shakes, falls, and grows back. With `boss: true` only the Tikbalang breaks
## it (`fall`), and it stays down until `restore`.

signal fell

const HOLD := 0.9
const SHAKE := 0.8
const GONE := 4.0
const COLOR := Color("#8d8a86")

enum { SOLID, SHAKING, DOWN }

var marker_id := ""
var boss := false
var phase := SOLID

var _cells: Dictionary = {}
var _size := 2.0
var _h := 0.0
var _t := 0.0
var _stood := 0.0
var _body: StaticBody3D = null
var _rock: Node3D = null


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	boss = bool(m.get("boss", false))
	_size = l.cell
	_h = float(int(m.get("h", 0)))
	add_to_group("crumble")
	_body = StaticBody3D.new()
	_body.collision_layer = 1 | 64
	_body.collision_mask = 0
	add_child(_body)
	_rock = Node3D.new()
	add_child(_rock)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(marker_id)
	var box := BoxShape3D.new()
	box.size = Vector3(_size, Kit.FLOOR_THICKNESS, _size)
	for c in LayoutValidator.marker_cells(m):
		_cells[c] = true
		var at := l.world_pos(c.x, c.y, _h) - pos
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.position = at - Vector3(0, Kit.FLOOR_THICKNESS * 0.5, 0)
		_body.add_child(cs)
		for i in 4:
			var o := Vector3(-0.5 + float(i % 2), -0.24 - rng.randf() * 0.03, -0.5 + float(i / 2))
			pen.box(at + o, Vector3(0.94, 0.46, 0.94), COLOR.lerp(Color("#6f6a68"), rng.randf()), Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE))
	_rock.add_child(mi)


func _physics_process(delta: float) -> void:
	_t += delta
	match phase:
		SOLID:
			if boss:
				return
			_stood = _stood + delta if _hero_on() else maxf(0.0, _stood - delta)
			if _stood >= HOLD:
				fall()
		SHAKING:
			_rock.position = Vector3(randf_range(-0.05, 0.05), randf_range(-0.04, 0.02), randf_range(-0.05, 0.05))
			if _t >= SHAKE:
				phase = DOWN
				_t = 0.0
				_body.collision_layer = 0
				fell.emit()
				Audio.sfx_at("rumble", global_position, 1.2, 2.0)
		DOWN:
			_rock.position.y -= (2.0 + 14.0 * _t) * delta
			_rock.visible = _t < 1.2
			if not boss and _t >= GONE and not _hero_on():
				restore()


## Shakes and drops.
func fall() -> void:
	if phase != SOLID:
		return
	phase = SHAKING
	_t = 0.0
	Audio.sfx_at("pebbles", global_position, 0.8, 4.0)


func restore() -> void:
	phase = SOLID
	_t = 0.0
	_stood = 0.0
	_rock.position = Vector3.ZERO
	_rock.visible = true
	_body.collision_layer = 1 | 64


func _hero_on() -> bool:
	var hero := Hero.current(get_tree())
	if hero == null:
		return false
	var p := hero.global_position
	return _cells.has(Vector2i(floori(p.x / _size), floori(p.z / _size))) and absf(p.y - _h) < 0.4
