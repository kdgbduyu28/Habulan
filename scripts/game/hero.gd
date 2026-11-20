class_name Hero
extends CharacterBody3D
## The player's hero: moves with the joystick/keys, auto-attacks the nearest enemy in
## range, taps skills, dodges, drinks potions.

signal hp_changed(hp: float, max_hp: float)
signal died
signal leveled(level: int)

const DODGE_DISTANCE := 3.5
const DODGE_TIME := 0.3
const DODGE_INVULN := 0.4
const DODGE_COOLDOWN := 2.0
const POTION_HEAL := 0.35
const POTION_COOLDOWN := 1.0
const HIT_ANIM_COOLDOWN := 0.7
const ATTACK_WINDUP := 0.18

var class_id := ""
var def: Dictionary
var stats: StatBlock
var hp := 100.0
var model: Node3D
var mat: ShaderMaterial
var anim: AnimDriver
var skills: Array = [] # of Skill
var legendary_ids: Array = []
var camera_yaw := deg_to_rad(45.0)
var input_enabled := true
var dead := false

var move_input_dir := Vector2.ZERO # from the on-screen joystick
var face_dir := Vector3(0, 0, 1)
var attack_timer := 0.5
var dodge_cooldown := 0.0
var potion_cooldown := 0.0
var invuln := 0.0
var shield_hp := 0.0
var shield_time := 0.0
var power_mult := 1.0
var power_buff_time := 0.0
var rooted := 0.0
var _dodge_time := 0.0
var _dodge_vel := Vector3.ZERO
var _hit_anim_cd := 0.0
var _busy := 0.0 # full-body skill lock (no movement)
var _rng := RandomNumberGenerator.new()


func setup(p_class_id: String) -> void:
	class_id = p_class_id
	def = Db.class_def(class_id)
	_rng.randomize()
	add_to_group("hero")
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.6
	shape.shape = cap
	shape.position.y = 0.8
	add_child(shape)

	model = Models.instance(def.model)
	add_child(model)
	Models.hide_meshes(model, def.get("hide_meshes", []))
	mat = Models.apply_tint(model, Color.WHITE)
	Models.set_shadows(model, Display.shadows_enabled())
	var player := Models.anim_player(model)
	if player != null:
		anim = AnimDriver.new(player, def.get("idle_anim", "Idle"), def.get("run_anim", "Running_A"))

	refresh_stats()
	hp = stats.max_hp
	skills.clear()
	for i in def.skills.size():
		skills.append(Skill.create(def.skills[i], self, i))


## Re-reads level and gear (after equipping, levelling).
func refresh_stats() -> void:
	var old_max := stats.max_hp if stats != null else 0.0
	stats = Game.stats(class_id)
	legendary_ids = Game.legendaries(class_id)
	if old_max > 0.0:
		hp = clampf(hp + (stats.max_hp - old_max), 1.0, stats.max_hp)
	hp_changed.emit(hp, stats.max_hp)


func hero_state() -> HeroState:
	return Game.save.roster.hero(class_id)


func has_legendary(id: String) -> bool:
	return id in legendary_ids


func move_speed() -> float:
	return float(def.get("move_speed", 4.5)) * (1.0 + stats.move_speed)


func power() -> float:
	return stats.power * power_mult


func is_alive() -> bool:
	return not dead


func is_invulnerable() -> bool:
	return invuln > 0.0 or dead


func move_input(dir: Vector2) -> void:
	move_input_dir = dir.limit_length(1.0)


func world_dir(dir: Vector2) -> Vector3:
	return Vector3(dir.x, 0.0, dir.y).rotated(Vector3.UP, camera_yaw)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_tick_timers(delta)
	if stats.hp_regen > 0.0 and hp < stats.max_hp:
		heal(stats.hp_regen * delta, false)

	var dir := move_input_dir
	if input_enabled:
		var keys := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if keys.length() > 0.1:
			dir = keys
		if Input.is_action_just_pressed("dodge"):
			dodge()
		if Input.is_action_just_pressed("potion"):
			drink_potion()
		for i in 3:
			if Input.is_action_just_pressed("skill_%d" % (i + 1)):
				use_skill(i)
	else:
		dir = Vector2.ZERO

	var max_speed := move_speed()
	if _dodge_time > 0.0:
		velocity = _dodge_vel
	elif _busy > 0.0 or rooted > 0.0:
		velocity = Vector3.ZERO
	else:
		var w := world_dir(dir)
		velocity = w * max_speed
		if w.length() > 0.1:
			face_dir = w.normalized()
	move_and_slide()
	global_position.y = 0.0
	rotation.y = lerp_angle(rotation.y, atan2(face_dir.x, face_dir.z), clampf(14.0 * delta, 0.0, 1.0))
	if anim != null:
		anim.set_move(velocity.length() / maxf(max_speed, 0.1) if _dodge_time <= 0.0 else 0.0)

	_auto_attack(delta)
	for s in skills:
		s.tick(delta)


func _tick_timers(delta: float) -> void:
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	potion_cooldown = maxf(potion_cooldown - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)
	_dodge_time = maxf(_dodge_time - delta, 0.0)
	_hit_anim_cd = maxf(_hit_anim_cd - delta, 0.0)
	_busy = maxf(_busy - delta, 0.0)
	rooted = maxf(rooted - delta, 0.0)
	if shield_time > 0.0:
		shield_time -= delta
		if shield_time <= 0.0:
			shield_hp = 0.0
	if power_buff_time > 0.0:
		power_buff_time -= delta
		if power_buff_time <= 0.0:
			power_mult = 1.0


# --- targeting & damage --------------------------------------------------------------

func enemies_in_play() -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("is_targetable") and e.is_targetable():
			out.append(e)
	return out


func nearest_enemy(max_range: float, from := Vector3.INF, exclude: Array = []) -> Node3D:
	var origin := global_position if from == Vector3.INF else from
	var list: Array = []
	var pts: Array = []
	for e in enemies_in_play():
		if e in exclude:
			continue
		list.append(e)
		pts.append(e.global_position)
	var i := Targeting.nearest_index(origin, pts, max_range)
	return list[i] if i >= 0 else null


func enemies_within(center: Vector3, radius: float) -> Array:
	var out: Array = []
	for e in enemies_in_play():
		var d := Vector2(e.global_position.x - center.x, e.global_position.z - center.z).length()
		if d <= radius + 0.4:
			out.append(e)
	return out


## Rolls and applies one hit on an enemy. Returns the damage dealt.
func deal(enemy: Node3D, multiplier: float) -> int:
	if enemy == null or not is_instance_valid(enemy) or not enemy.is_targetable():
		return 0
	var hit := CombatMath.roll_hit(power(), multiplier, enemy.defence(), stats.crit_chance,
		stats.crit_mult, _rng)
	enemy.take_damage(hit.amount, hit.crit, global_position)
	if stats.lifesteal > 0.0:
		heal(hit.amount * stats.lifesteal, false)
	return hit.amount


func face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length() > 0.05:
		face_dir = d.normalized()


func _auto_attack(delta: float) -> void:
	attack_timer -= delta
	if attack_timer > 0.0 or _busy > 0.0 or _dodge_time > 0.0:
		return
	var atk: Dictionary = def.attack
	var target := nearest_enemy(float(atk.range))
	if target == null:
		attack_timer = 0.1
		return
	attack_timer = float(atk.interval) / (1.0 + stats.attack_speed)
	face(target.global_position)
	if anim != null:
		anim.upper(atk.anim)
	Audio.sfx(atk.get("sfx", "slash"), global_position)
	get_tree().create_timer(ATTACK_WINDUP, false).timeout.connect(_resolve_attack.bind(target))


func _resolve_attack(target: Node3D) -> void:
	if dead:
		return
	var atk: Dictionary = def.attack
	if atk.kind == "melee_arc":
		var half := deg_to_rad(float(atk.arc_deg) * 0.5)
		for e in enemies_within(global_position, float(atk.range) + 0.3):
			var to: Vector3 = e.global_position - global_position
			to.y = 0.0
			if to.length() < 0.6 or absf(face_dir.signed_angle_to(to.normalized(), Vector3.UP)) <= half:
				deal(e, float(atk.multiplier))
	else:
		var from := global_position + Vector3(0, 1.1, 0) + face_dir * 0.5
		var aim: Vector3 = face_dir
		if is_instance_valid(target):
			aim = (target.global_position + Vector3(0, 0.8, 0) - from).normalized()
		Projectile.fire(get_parent(), from, aim, float(atk.speed), float(atk.multiplier), self,
			0, float(atk.range) + 2.0, Db.hex_color(atk.get("projectile_color", "#ffffff")))


# --- actions -------------------------------------------------------------------------

func use_skill(i: int) -> void:
	if dead or not input_enabled or i < 0 or i >= skills.size():
		return
	var s: Skill = skills[i]
	if not s.unlocked():
		Audio.sfx("ui_error")
		return
	if not s.can_cast():
		return
	s.cast()


## Full-body skill animation; stops movement for `lock` seconds.
func play_skill_anim(anim_name: String, lock := 0.0) -> void:
	if anim != null:
		if lock > 0.0:
			anim.full(anim_name)
		else:
			anim.upper(anim_name)
	_busy = maxf(_busy, lock)


func dodge() -> void:
	if dead or dodge_cooldown > 0.0 or rooted > 0.0:
		return
	var w := world_dir(move_input_dir)
	var keys := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if keys.length() > 0.1:
		w = world_dir(keys)
	var dir := w.normalized() if w.length() > 0.1 else face_dir
	face_dir = dir
	dodge_cooldown = DODGE_COOLDOWN
	invuln = maxf(invuln, DODGE_INVULN)
	_dodge_time = DODGE_TIME
	_dodge_vel = dir * (DODGE_DISTANCE / DODGE_TIME)
	_busy = 0.0
	if anim != null:
		anim.full(def.get("dodge_anim", "Dodge_Forward"))
	Audio.sfx("dodge", global_position)


func drink_potion() -> void:
	if dead or potion_cooldown > 0.0 or hp >= stats.max_hp:
		return
	if not Game.use_potion():
		Audio.sfx("ui_error")
		return
	potion_cooldown = POTION_COOLDOWN
	heal(stats.max_hp * POTION_HEAL * (1.0 + stats.potion_heal), true)
	Audio.sfx("potion", global_position)


func heal(amount: float, show := true) -> void:
	if dead or amount <= 0.0:
		return
	var before := hp
	hp = minf(hp + amount, stats.max_hp)
	if show and hp - before >= 1.0:
		Fx.float_text(get_parent(), global_position, "+%d" % roundi(hp - before), Color("#6fe07a"))
	hp_changed.emit(hp, stats.max_hp)


func defence() -> float:
	return stats.defence


## Enemies call this with damage already reduced by the hero's defence.
func take_hit(amount: int, from: Vector3) -> void:
	if is_invulnerable() or amount <= 0:
		return
	var dmg := float(amount)
	if shield_hp > 0.0:
		var absorbed := minf(shield_hp, dmg)
		shield_hp -= absorbed
		dmg -= absorbed
		if shield_hp <= 0.0:
			shield_time = 0.0
			for s in skills:
				s.on_shield_broken()
	if dmg <= 0.0:
		return
	hp -= dmg
	Fx.flash(mat, self)
	Fx.damage_number(get_parent(), global_position, roundi(dmg), false, Color("#ff6b6b"))
	Audio.sfx("hit", global_position)
	if _hit_anim_cd <= 0.0 and _busy <= 0.0 and anim != null and dmg >= stats.max_hp * 0.08:
		anim.upper(def.get("hit_anim", "Hit_A"))
		_hit_anim_cd = HIT_ANIM_COOLDOWN
	hp_changed.emit(maxf(hp, 0.0), stats.max_hp)
	if hp <= 0.0:
		_die()


func _die() -> void:
	dead = true
	hp = 0.0
	velocity = Vector3.ZERO
	if anim != null:
		anim.die(def.get("death_anim", "Death_A"))
	died.emit()


## Brief invulnerable hop to a point (Leap Slam).
func leap_to(point: Vector3, time: float) -> void:
	invuln = maxf(invuln, time + 0.1)
	_busy = maxf(_busy, time + 0.15)
	face(point)
	var tw := create_tween()
	tw.tween_property(self, "global_position", Vector3(point.x, 0.0, point.z), time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if model != null:
		var up := create_tween()
		up.tween_property(model, "position:y", 1.6, time * 0.5).set_ease(Tween.EASE_OUT)
		up.tween_property(model, "position:y", 0.0, time * 0.5).set_ease(Tween.EASE_IN)


func add_shield(amount: float, time: float) -> void:
	shield_hp = amount
	shield_time = time


func buff_power(bonus: float, time: float) -> void:
	power_mult = 1.0 + bonus
	power_buff_time = time


func camera() -> IsoCamera:
	var cams := get_tree().get_nodes_in_group("iso_camera")
	return cams[0] if not cams.is_empty() else null
