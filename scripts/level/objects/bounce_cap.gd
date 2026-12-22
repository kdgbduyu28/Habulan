class_name BounceCap
extends Node3D
## A springy mushroom (marker `bounce`: `to` [col, row]). Stepping on it throws the hero in an
## arc that always lands on `to`, whoever they are.

const REACH := 0.8
const LIFT_TIME := 0.5

var marker_id := ""
var dest := Vector3.ZERO

var _cap: Node3D = null
var _cool := 0.0


func setup(l: LevelLayout, m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("bounce")
	var to := LayoutValidator.to_cell(m)
	dest = l.world_pos(to.x, to.y, float(LevelBuilder.floor_height(l.cell_at(to.x, to.y))))
	_cap = Node3D.new()
	add_child(_cap)
	var pen := MeshPen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	BurrowLook.mushroom(pen, rng, Vector3.ZERO, 0.22, 0.95, Color("#c23a6a"), Color("#ff9ab0"))
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.45))
	_cap.add_child(mi)


## The arc's flight time and extra height for a throw of `flat` metres that rises `rise`.
static func throw_time(flat: float, rise: float) -> float:
	return LIFT_TIME + 0.035 * flat + 0.05 * maxf(rise, 0.0)


static func throw_peak(flat: float, rise: float) -> float:
	return 1.4 + 0.08 * flat + 0.5 * maxf(rise, 0.0)


func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	var hero := Hero.current(get_tree())
	if hero == null or _cool > 0.0:
		return
	var d := hero.global_position - global_position
	if absf(d.y) < 0.7 and Vector2(d.x, d.z).length() < REACH and hero.velocity.y <= 0.5:
		throw(hero)


func throw(hero: Hero) -> void:
	var from := hero.global_position
	var flat := Vector2(dest.x - from.x, dest.z - from.z).length()
	var rise := dest.y - from.y
	var peak := throw_peak(flat, rise)
	var land := dest + Vector3.UP * 0.05
	var path := func(t: float) -> Vector3:
		return from.lerp(land, t) + Vector3.UP * 4.0 * peak * t * (1.0 - t)
	if not hero.traversal.start_ride(path, throw_time(flat, rise), dest):
		return
	_cool = 0.4
	Audio.sfx("flutter", 0.7)
	var tw := create_tween()
	_cap.scale = Vector3(1.25, 0.45, 1.25)
	tw.tween_property(_cap, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
