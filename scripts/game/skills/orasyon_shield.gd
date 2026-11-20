extends Skill
## A shield that absorbs 40% of max HP for 6 s. Max rank: it bursts when broken.

var _bubble: MeshInstance3D


func _perform(_target: Node3D) -> void:
	hero.play_skill_anim(def.anim, 0.0)
	hero.add_shield(hero.stats.max_hp * float(def.absorb), float(def.duration))
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	_bubble.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.6, 1.0, 0.22)
	_bubble.material_override = mat
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.position.y = 1.0
	hero.add_child(_bubble)
	later(float(def.duration), _expire)


func tick(delta: float) -> void:
	super.tick(delta)
	if _bubble != null and is_instance_valid(_bubble) and hero.shield_hp <= 0.0:
		_expire()


func _expire() -> void:
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null


func on_shield_broken() -> void:
	_expire()
	var mult := bonus("burst_multiplier")
	if mult > 0.0:
		var r := float(def.max_rank_bonus.burst_radius)
		Fx.ring(world(), hero.global_position, r, Color(0.8, 0.6, 1.0, 0.8), 0.3)
		hit_area(hero.global_position, r, mult)
