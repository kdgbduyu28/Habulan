class_name Silhouette
extends Node3D
## One of the Tikbalang's false shapes. It paws, rears and charges down its own lane exactly when
## he does, but it has no shadow under it and its hooves raise no dust. One hit, or Teks's reveal,
## undoes it; being run over by one only stings.

const STING_Q := 1
const FADE := 0.35

var lane_from := Vector3.ZERO
var lane_dir := Vector3.FORWARD
var lane_len := 10.0
var speed := 13.0
var running := false

var _gone := false
var _run := 0.0
var _hit := false
var _look: TikbalangLook = null
var _hurtbox: Hurtbox = null


func setup(def: Dictionary, height: float) -> void:
	add_to_group("silhouette")
	_look = TikbalangLook.new()
	add_child(_look)
	_look.build(def, height)
	for mi in _look.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hurtbox = Hurtbox.new()
	_hurtbox.set_team("enemy")
	_hurtbox.owner_node = self
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.6
	cap.height = 2.2
	cs.shape = cap
	cs.position.y = 1.1
	_hurtbox.add_child(cs)
	add_child(_hurtbox)


func place(from: Vector3, dir: Vector3, length: float) -> void:
	lane_from = from
	lane_dir = dir
	lane_len = length
	global_position = from
	rotation.y = atan2(-dir.x, -dir.z)
	reset_physics_interpolation()
	_look.pose("paw")


func charge() -> void:
	running = true
	_look.pose("run")


func take_hit(_info: HitInfo) -> void:
	dispel()


func is_alive() -> bool:
	return not _gone


func dispel() -> void:
	if _gone:
		return
	_gone = true
	Audio.sfx_at("poof", global_position)
	_hurtbox.set_deferred("monitorable", false)
	_look.die(FADE)
	get_tree().create_timer(FADE).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	_look.idle(delta)
	if not running or _gone:
		return
	_run += speed * delta
	global_position = lane_from + lane_dir * minf(_run, lane_len)
	var hero := Hero.current(get_tree())
	if not _hit and hero != null and hero.global_position.distance_to(global_position) < 1.3:
		_hit = true
		var info := HitInfo.new()
		info.source = "silhouette"
		info.damage_q = STING_Q
		info.damage = 0
		info.knock = lane_dir * 3.0
		info.from_pos = global_position
		hero.take_hit(info)
		dispel()
	elif _run >= lane_len:
		dispel()
