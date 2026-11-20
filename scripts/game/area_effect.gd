class_name AreaEffect
extends Node3D
## Ground area that damages enemies inside it on a timer (fire trail, arrow rain).

var radius := 2.0
var ticks := 3
var interval := 0.5
var mult := 0.5
var hero: Hero
var color := Color(1, 0.5, 0.2, 0.4)
var rain := false
var _t := 0.0
var _done := 0


static func spawn(parent: Node, at: Vector3, p_radius: float, p_ticks: int, p_interval: float,
		p_mult: float, p_hero: Hero, p_color: Color, p_rain := false) -> AreaEffect:
	var a := AreaEffect.new()
	a.radius = p_radius
	a.ticks = p_ticks
	a.interval = p_interval
	a.mult = p_mult
	a.hero = p_hero
	a.color = p_color
	a.rain = p_rain
	a.position = Vector3(at.x, 0.0, at.z)
	parent.add_child(a)
	return a


func _ready() -> void:
	Fx.disc(self, global_position, radius, color, ticks * interval + 0.2)
	_t = interval * 0.5


func _physics_process(delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		queue_free()
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = interval
	_done += 1
	if rain:
		for n in 3:
			var off := Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius)).limit_length(radius)
			Fx.line(get_parent(), global_position + off + Vector3(0, 5, 0), global_position + off,
				Color("#ffe1a1"), 0.12)
	for e in hero.enemies_within(global_position, radius):
		hero.deal(e, mult)
	if _done >= ticks:
		queue_free()
