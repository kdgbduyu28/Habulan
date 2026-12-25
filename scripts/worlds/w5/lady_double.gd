class_name LadyDouble
extends Node3D
## One of the White Lady's false selves. It keeps her distance and does what she does from another
## side, but nothing shines in the ground under it. One blow, Teks's reveal or the Echo Bell undoes
## it; its sleeve only stings.

const STING_Q := 1
const FADE := 0.4

var lady: WhiteLady = null
var angle := 0.0

var _gone := false
var _hit := false
var _look: LadyLook = null
var _hurtbox: Hurtbox = null


func setup(p_lady: WhiteLady, p_angle: float, def: Dictionary, height: float) -> void:
	lady = p_lady
	angle = p_angle
	add_to_group("lady_double")
	_look = LadyLook.new()
	add_child(_look)
	_look.build(def, height)
	for mi in _look.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hurtbox = LevelBuilder.make_hurtbox(self, Vector3(1.1, 2.0, 1.1), Vector3(0, 1.0, 0))
	add_child(_hurtbox)


func is_alive() -> bool:
	return not _gone


func take_hit(_info: HitInfo) -> void:
	dispel()


func dispel() -> void:
	if _gone:
		return
	_gone = true
	Audio.sfx_at("poof", global_position, 1.3)
	_hurtbox.set_deferred("monitorable", false)
	_look.die(FADE)
	get_tree().create_timer(FADE).timeout.connect(queue_free)


func copy_pose(p: String) -> void:
	_look.pose(p)
	if p == "reach":
		_hit = false


func _physics_process(delta: float) -> void:
	_look.idle(delta)
	if _gone or lady == null or not is_instance_valid(lady):
		return
	var hero := Hero.current(get_tree())
	if hero == null:
		return
	var off := lady.global_position - hero.global_position
	off.y = 0.0
	var at := hero.global_position + off.rotated(Vector3.UP, angle)
	at.y = lady.home.y
	var from := at - lady.home
	if from.length() > WhiteLady.KEEP:
		at = lady.home + from.normalized() * WhiteLady.KEEP
	global_position = global_position.move_toward(at, 9.0 * delta)
	var to := hero.global_position - global_position
	rotation.y = atan2(-to.x, -to.z)
	if lady.state() == "sweep" and not _hit and Vector2(to.x, to.z).length() < 2.6:
		_hit = true
		var info := HitInfo.new()
		info.source = "lady_double"
		info.damage_q = STING_Q
		info.damage = 0
		info.from_pos = global_position
		info.knock = to.normalized() * 2.0
		hero.take_hit(info)
