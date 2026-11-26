class_name Hitbox
extends Area3D
## Deals a HitInfo to each overlapping Hurtbox at most once per fire().
## Hero hitbox (team "hero") masks enemy_hit (16); enemy hitbox masks hero_hit (8).

var _info: HitInfo = null
var _time_left := 0.0
var _active := false
var _hit: Dictionary = {}


func _init() -> void:
	collision_layer = 0
	monitorable = false
	monitoring = false


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	set_physics_process(false)


func set_team(team: String) -> void:
	collision_layer = 0
	collision_mask = Hurtbox.LAYER_ENEMY_HIT if team == "hero" else Hurtbox.LAYER_HERO_HIT


func is_active() -> bool:
	return _active


func fire(info: HitInfo, duration: float) -> void:
	_info = info
	_time_left = duration
	_hit.clear()
	_active = true
	set_deferred("monitoring", true)
	set_physics_process(true)


func cancel() -> void:
	_active = false
	_info = null
	_hit.clear()
	set_deferred("monitoring", false)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	# Areas already overlapping when monitoring switched on (no area_entered for them).
	if monitoring:
		for area in get_overlapping_areas():
			_try_hit(area)
	_time_left -= delta
	if _time_left <= 0.0:
		cancel()


func _on_area_entered(area: Area3D) -> void:
	if _active:
		_try_hit(area)


func _try_hit(area: Area3D) -> void:
	var hurtbox := area as Hurtbox
	if hurtbox == null or _hit.has(hurtbox):
		return
	_hit[hurtbox] = true
	var target := hurtbox.owner_node
	if target == null or not target.has_method("take_hit"):
		return
	if _info.from_pos == Vector3.ZERO:
		_info.from_pos = global_position
	target.take_hit(_info)
