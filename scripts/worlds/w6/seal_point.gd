class_name SealPoint
extends StaticBody3D
## One of the three points that hold Hari ng Kadiliman's veil up (marker `seal_point`: `style`
## brace | sigil | order). Any hero's blows wear it down; the hero it suits does it three times
## faster (Totoy leans on the brace, Nene hits the high sigil, Teks reads the order).

signal broken

const WORK := 12
const SUITED := 3
const GAP := 0.16
const SUITS := {"brace": ["totoy", "BRACE"], "sigil": ["nene", "SIGIL"], "order": ["teks", "ORDER"]}
const TINTS := {"brace": Color("#ff6a50"), "sigil": Color("#ffc84a"), "order": Color("#b98cff")}

var marker_id := ""
var style := "brace"
var left := 0

var _gap := 0.0
var _hum: MeshInstance3D = null
var _glow: GlowRing = null
var _label: Label3D = null
var _box: Hurtbox = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	style = str(m.get("style", "brace"))
	add_to_group("seal_point")
	collision_layer = 1
	collision_mask = 0
	var tint: Color = TINTS.get(style, Color.WHITE)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 2.2
	cs.shape = cyl
	cs.position.y = 1.1
	add_child(cs)
	var pen := MeshPen.new()
	W6Look.plinth(pen, 0.62, 0.35)
	pen.box(Vector3(0, 1.2, 0), Vector3(0.55, 1.8, 0.55), Color("#5a4a70"), Basis(Vector3.UP, 0.4))
	for y: float in [0.5, 2.0]:
		pen.box(Vector3(0, y, 0), Vector3(0.66, 0.12, 0.66), W6Look.GOLD, Basis(Vector3.UP, 0.4))
	var stone := MeshInstance3D.new()
	stone.mesh = pen.commit(Flora.material(Color.WHITE, 0.1))
	add_child(stone)
	var sp := MeshPen.new()
	match style:
		"brace":  # a wheel to lean on
			for i in 8:
				var a := TAU * float(i) / 8.0
				sp.box(Vector3(cos(a) * 0.62, 1.2 + sin(a) * 0.62, -0.36), Vector3(0.44, 0.13, 0.13), tint, Basis(Vector3.BACK, a + PI * 0.5))
				sp.box(Vector3(cos(a) * 0.3, 1.2 + sin(a) * 0.3, -0.36), Vector3(0.6, 0.07, 0.07), tint, Basis(Vector3.BACK, a))
		"sigil":  # an eye held up high
			sp.tube([Vector3(0, 2.5, -0.3), Vector3(0, 2.5, 0.3)], 0.42, 0.42, 10, tint)
			for i in 6:
				var a := TAU * float(i) / 6.0
				sp.tube([Vector3(cos(a) * 0.5, 2.5 + sin(a) * 0.5, 0), Vector3(cos(a) * 0.95, 2.5 + sin(a) * 0.95, 0)], 0.09, 0.0, 4, tint)
		_:  # three plates, read bottom to top
			for i in 3:
				sp.box(Vector3(0, 0.75 + 0.55 * float(i), -0.34), Vector3(0.6 - 0.1 * float(i), 0.3, 0.1), tint.lerp(Color.WHITE, 0.2 * float(i)), Basis(Vector3.BACK, 0.3 * (float(i) - 1.0)))
	_hum = MeshInstance3D.new()
	_hum.mesh = sp.commit(Flora.material(Color.WHITE, 0.9))
	add_child(_hum)
	_glow = GlowRing.make(1.5, tint)
	add_child(_glow)
	_label = Label3D.new()
	_label.text = str((SUITS.get(style, ["", ""]) as Array)[1])
	_label.modulate = tint
	_label.outline_modulate = UiKit.INK
	_label.outline_size = 16
	_label.font_size = 56
	_label.pixel_size = 0.01
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 3.6
	if UiKit.font() != null:
		_label.font = UiKit.font()
	add_child(_label)
	_box = Hurtbox.new()
	_box.set_team("enemy")
	_box.owner_node = self
	var hs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 3.4
	hs.shape = cap
	hs.position.y = 1.7
	_box.add_child(hs)
	add_child(_box)
	sleep()


func is_alive() -> bool:
	return left > 0


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.5


## Lights it: it has to be broken now.
func wake() -> void:
	left = WORK
	add_to_group("lockable")
	_box.collision_layer = Hurtbox.LAYER_ENEMY_HIT
	_show()


## Dark: broken, or not needed.
func sleep() -> void:
	left = 0
	remove_from_group("lockable")
	_box.set_deferred("collision_layer", 0)
	_show()


## How much one blow from `hero_id` wears off a point of this style.
static func work_for(p_style: String, hero_id: String, heavy: bool) -> int:
	var n := 2 if heavy else 1
	return n * (SUITED if str((SUITS.get(p_style, [""]) as Array)[0]) == hero_id else 1)


func take_hit(info: HitInfo) -> void:
	if left <= 0 or info == null or _gap > 0.0:
		return
	_gap = GAP
	var hero := Hero.current(get_tree())
	left = maxi(0, left - work_for(style, hero.hero_id if hero != null else "", info.heavy))
	Audio.sfx_at("seal_hit", global_position, 0.8 + 0.7 * (1.0 - float(left) / float(WORK)))
	_show()
	if left == 0:
		Audio.sfx_at("seal_break", global_position, 1.1, 3.0)
		var lv := get_tree().get_first_node_in_group("level") as Level
		if lv != null:
			lv.dust(lock_point(), 14, 1.5)
		sleep()
		broken.emit()


func _physics_process(delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	if left > 0:
		_hum.position.y = 0.05 * sin(Time.get_ticks_msec() * 0.005)


func _show() -> void:
	_hum.visible = left > 0
	_label.visible = left > 0
	_glow.visible = left > 0
	_glow.set_fill(1.0 - float(left) / float(WORK))
