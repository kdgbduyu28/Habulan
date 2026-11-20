class_name Enemy
extends CharacterBody3D
## A monster. Stats from data/enemies.json; behaviour from a Brain (enemy_brains/<brain>.gd).

signal died(enemy: Enemy)
signal hp_changed(hp: float, max_hp: float)

const LEVEL_SCALE := 0.15
const ELITE_HP := 3.0
const ELITE_SCALE := 1.3
const ELITE_XP := 2.5
const POTION_DROP := 0.08

var enemy_id := ""
var def: Dictionary
var elite := false
var level := 1
var max_hp := 10.0
var hp := 10.0
var power := 5.0
var defence_value := 0.0
var speed := 3.0
var source := "normal" # loot source: normal / elite / boss / ambient
var loot_dungeon: Dictionary = {}
var no_rewards := false # boss summons give nothing
var model: Node3D
var mat: ShaderMaterial
var anim: AnimDriver
var brain: Brain
var dead := false
var hidden := false
var stun_time := 0.0
var root_time := 0.0
var attack_cd := 0.0
var rng := RandomNumberGenerator.new()
var _knock := Vector3.ZERO


static func spawn(parent: Node3D, id: String, at: Vector3, p_level: int, p_elite := false,
		p_loot: Dictionary = {}, p_source := "", p_no_rewards := false) -> Enemy:
	var e := Enemy.new()
	e.position = Vector3(at.x, 0.0, at.z)
	e.setup(id, p_elite, p_level, p_loot, p_source, p_no_rewards)
	parent.add_child(e)
	return e


func setup(id: String, p_elite: bool, p_level: int, p_loot: Dictionary, p_source: String,
		p_no_rewards: bool) -> void:
	enemy_id = id
	def = Db.enemy(id)
	elite = p_elite
	level = maxi(p_level, 1)
	loot_dungeon = p_loot
	no_rewards = p_no_rewards
	var boss := bool(def.get("boss", false))
	source = p_source if p_source != "" else ("boss" if boss else ("elite" if elite else "normal"))
	var scale_f := 1.0 + LEVEL_SCALE * (level - 1)
	max_hp = float(def.get("hp", 20)) * scale_f * (ELITE_HP if elite else 1.0)
	hp = max_hp
	power = float(def.get("power", 5)) * scale_f
	defence_value = float(def.get("defence", 0))
	speed = float(def.get("speed", 3.0))
	rng.randomize()


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4  # layer 3: enemy
	collision_mask = 1 | 2 | 4
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	var s := float(def.get("scale", 1.0)) * (ELITE_SCALE if elite else 1.0)
	cap.radius = clampf(0.4 * s, 0.25, 1.4)
	cap.height = maxf(1.6 * s, cap.radius * 2.0)
	shape.shape = cap
	shape.position.y = cap.height * 0.5
	add_child(shape)

	model = Models.instance(def.get("model", ""))
	model.scale = Vector3.ONE * s
	add_child(model)
	var tint := Db.hex_color(def.get("tint", "#ffffff"))
	mat = Models.apply_tint(model, tint, 1.2 if elite else 0.0, Color("#ff6a3a"))
	Models.set_shadows(model, Display.shadows_enabled() and (elite or bool(def.get("boss", false))))
	var player := Models.anim_player(model)
	if player != null:
		var idle := "Idle_Combat" if player.has_animation("Idle_Combat") else "Idle"
		anim = AnimDriver.new(player, idle, "Running_A")
	var brain_id: String = def.get("brain", "chaser")
	var path := "res://scripts/game/enemy_brains/%s.gd" % brain_id
	var script: GDScript = load(path) if ResourceLoader.exists(path) else load("res://scripts/game/enemy_brains/chaser.gd")
	brain = script.new(self)
	attack_cd = rng.randf_range(0.2, 0.8)


func is_targetable() -> bool:
	return not dead and not hidden


func is_boss() -> bool:
	return bool(def.get("boss", false))


func defence() -> float:
	return defence_value


func display_name() -> String:
	return ("Elite " if elite else "") + str(def.get("name", enemy_id))


func hero() -> Hero:
	var hs := get_tree().get_nodes_in_group("hero")
	return hs[0] if not hs.is_empty() else null


func _physics_process(delta: float) -> void:
	if dead:
		return
	stun_time = maxf(stun_time - delta, 0.0)
	root_time = maxf(root_time - delta, 0.0)
	attack_cd = maxf(attack_cd - delta, 0.0)
	if stun_time > 0.0:
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, 20.0 * delta)
		move_and_slide()
		if anim != null:
			anim.set_move(0.0)
		return
	brain.physics(delta)
	if _knock.length() > 0.05:
		velocity += _knock
		_knock = _knock.move_toward(Vector3.ZERO, 20.0 * delta)
	move_and_slide()
	global_position.y = 0.0


## Walk toward a point (stops if rooted). speed_mult scales base speed.
func walk_toward(point: Vector3, speed_mult := 1.0) -> void:
	var to := point - global_position
	to.y = 0.0
	if root_time > 0.0 or to.length() < 0.05:
		velocity = Vector3.ZERO
	else:
		velocity = to.normalized() * speed * speed_mult
		face(point)
	if anim != null:
		anim.set_move(velocity.length() / maxf(speed, 0.1))


func stop() -> void:
	velocity = Vector3.ZERO
	if anim != null:
		anim.set_move(0.0)


func face(point: Vector3) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.25)


func distance_to_hero() -> float:
	var h := hero()
	if h == null:
		return INF
	return Vector2(h.global_position.x - global_position.x, h.global_position.z - global_position.z).length()


## Hits the hero for power x mult (defence applied). Returns damage dealt.
func strike(mult := 1.0) -> int:
	var h := hero()
	if h == null or h.dead:
		return 0
	var hit := CombatMath.roll_hit(power, mult, h.defence(), 0.05, 1.5, rng)
	h.take_hit(hit.amount, global_position)
	return hit.amount


func take_damage(amount: int, crit: bool, from: Vector3) -> void:
	if not is_targetable():
		return
	hp -= amount
	Fx.flash(mat, self)
	Fx.damage_number(get_parent(), global_position, amount, crit)
	Audio.sfx("hit", global_position)
	if not is_boss():
		var away := global_position - from
		away.y = 0.0
		if away.length() > 0.01:
			_knock = away.normalized() * (3.0 if crit else 1.5)
	hp_changed.emit(maxf(hp, 0.0), max_hp)
	if brain != null:
		brain.on_hurt(amount)
	if hp <= 0.0:
		die()


func stun(t: float) -> void:
	if is_boss():
		t *= 0.35
	stun_time = maxf(stun_time, t)


func root(t: float) -> void:
	if is_boss():
		t *= 0.5
	root_time = maxf(root_time, t)


func die() -> void:
	if dead:
		return
	dead = true
	hidden = false
	remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	if anim != null:
		anim.die("Death_A")
	if not no_rewards:
		_rewards()
	died.emit(self)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(model, "position:y", -1.2, 0.6)
	tw.tween_callback(queue_free)


func _rewards() -> void:
	Game.mark_met(enemy_id)
	var xp := float(def.get("xp", 0)) * (ELITE_XP if elite else 1.0)
	if source == "ambient":
		xp *= 0.3
	Game.add_run_xp(roundi(xp))
	var h := hero()
	var class_id := h.class_id if h != null else Game.save.active_hero
	var roller := LootRoller.new(Game.rng)
	var parent := get_parent()
	var at := global_position
	var gold := roller.roll_gold(loot_dungeon, source)
	if gold > 0:
		LootDrop.spawn(parent, at, "gold", gold)
	var item := roller.roll_item(source, loot_dungeon, class_id)
	if item != null:
		LootDrop.spawn(parent, at + Vector3(0.6, 0, 0.3), "item", item)
	if source == "normal" and Game.save.potions < Game.save.potion_slots and rng.randf() < POTION_DROP:
		LootDrop.spawn(parent, at + Vector3(-0.5, 0, 0.2), "potion", 1)
