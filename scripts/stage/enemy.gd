class_name Enemy
extends CharacterBody2D
## One enemy (all World 1 kinds). Ground walkers collide with the world (layer 1 mask);
## fliers (enemies.json "flying") have gravity off and pass through everything. The
## brain (a child EnemyBrain, chosen by id or the def's "brain" key) steers; this class
## owns hp, hit flash, telegraph flash, contact damage, knockback, death and drops.
##
## Layer 3 (enemy), mask 1 (world; fliers 0). Group "enemy". A contact Area2D (layer 3,
## mask 2) damages the hero on overlap: hero.take_hit(contact * difficulty, x).
## Origin = feet for ground rigs, body centre for fliers.

signal died(enemy: Enemy)
## kind "coin" at a world position; Stage spawns the Pickup.
signal dropped(kind: String, at: Vector2)
## After every hit and on death (hp already updated); the boss bar listens.
signal hp_changed(hp: int, max_hp: int)

const GROUP := "enemy"
const GRAVITY := 2200.0
const MAX_FALL := 1400.0
const HIT_RECOIL := 0.7
const KNOCK_TIME := 0.15
const RISE_TIME := 0.55
const RISE_DEPTH := 90.0
const DIE_TIME := 0.85
const CULL_BEHIND := 800.0
const HEAVY_HP := 300
const DEFAULT_SPEED := 140.0
## Collision size per rig-less enemy id (before def "scale"); default for anything else.
const SIZES := {
	"bat": Vector2(30, 26), "crawler": Vector2(66, 84), "flier": Vector2(44, 76),
	"aswang_matriarch": Vector2(66, 84), "aswang_queen": Vector2(44, 76),
}
const DEFAULT_SIZE := Vector2(60, 80)

var id := ""
var def: Dictionary = {}
var difficulty := 1.0
var max_hp := 1
var hp := 1
var contact_damage := 0.0
var speed := DEFAULT_SPEED
var flying := false
var dead := false
## Brains set this for a moment (the queen's roar): hit() does nothing.
var invulnerable := false
var tags: Array = []
var rig: Rig
var brain: EnemyBrain
## Set by Spawner (or tests) after setup.
var hero: Node2D
var layout: StageLayout
var camera: Camera2D
## > 0 for a moment after biting the hero (brains may back off).
var recoil_t := 0.0
## Spawner hook: func(id: String, at: Vector2, source: Enemy) -> Enemy (null if refused).
var summoner: Callable

var _contact: Area2D
var _shape_node: CollisionShape2D
var _contact_shape_node: CollisionShape2D
var _tele_t := 0.0
var _tele_clock := 0.0
var _knock_t := 0.0
var _rise_t := 0.0
var _die_t := 0.0
var _rise_layer := 0
var _rise_mask := 0


func _init() -> void:
	collision_layer = 1 << 2
	collision_mask = 1 << 0
	process_priority = 10  # after RigAnimator, which rewrites the flash every frame
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	add_to_group(GROUP)


func setup(p_id: String, p_difficulty: float) -> void:
	id = p_id
	difficulty = p_difficulty
	def = Db.enemy(p_id)
	if def.is_empty():
		push_error("Enemy: unknown enemy id '%s'" % p_id)
	max_hp = maxi(1, roundi(float(def.get("hp", 10)) * difficulty))
	hp = max_hp
	contact_damage = float(def.get("contact", 0)) * difficulty
	speed = float(def.get("speed", DEFAULT_SPEED))
	flying = bool(def.get("flying", false))
	tags = def.get("tags", [])
	name = "Enemy_" + id

	var k := float(def.get("scale", 1.0))
	rig = Rig.build(str(def.get("rig", id)))
	rig.scale = Vector2(k, k)
	add_child(rig)
	if def.has("tint"):
		rig.tint(Db.hex_color(str(def.tint)))

	var size: Vector2 = SIZES.get(id, DEFAULT_SIZE) * k
	var shape := RectangleShape2D.new()
	shape.size = size
	var centre := Vector2.ZERO if flying else Vector2(0.0, -size.y * 0.5)
	_shape_node = CollisionShape2D.new()
	_shape_node.shape = shape
	_shape_node.position = centre
	add_child(_shape_node)
	if flying:
		collision_mask = 0

	_contact = Area2D.new()
	_contact.collision_layer = 1 << 2
	_contact.collision_mask = 1 << 1
	var cshape := RectangleShape2D.new()
	cshape.size = size + Vector2(8, 8)
	_contact_shape_node = CollisionShape2D.new()
	_contact_shape_node.shape = cshape
	_contact_shape_node.position = centre
	_contact.add_child(_contact_shape_node)
	add_child(_contact)

	if bool(def.get("crown", false)):
		var crown := _Crown.new()
		crown.position = Vector2(0.0, centre.y - size.y * 0.5)
		crown.z_index = 1
		crown.scale = Vector2(k, k) * 0.7
		add_child(crown)

	brain = _make_brain(str(def.get("brain", id)))
	if brain != null:
		add_child(brain)
	rig.play("idle")


## Placeholder crown (PlaceholderArt) for the queen; sits on top of the collision box.
class _Crown extends Node2D:
	func _draw() -> void:
		PlaceholderArt.draw_crown(self, 60.0)


## Brains by id.
static func _make_brain(key: String) -> EnemyBrain:
	match key:
		"bat":
			return BatBrain.new()
		"crawler":
			return CrawlerBrain.new()
		"flier":
			return FlierBrain.new()
		"aswang_matriarch":
			return MatriarchBrain.new()
		"aswang_queen":
			return QueenBrain.new()
	return null


## Rise out of the ground: untouchable, below the surface, climbing for RISE_TIME.
## Call after the enemy is in the tree at its final (surface) position.
func rise() -> void:
	_rise_t = RISE_TIME
	_rise_layer = collision_layer
	_rise_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	_contact.monitoring = false
	global_position.y += RISE_DEPTH


func is_rising() -> bool:
	return _rise_t > 0.0


# --- helpers for brains ---------------------------------------------------

func face_dir(dir: int) -> void:
	rig.set_facing(dir)


func face_toward(x: float) -> void:
	var d := x - global_position.x
	if absf(d) > 4.0:
		rig.set_facing(1 if d > 0.0 else -1)


func play(state: String) -> void:
	rig.play(state)


## Brief white flash warning of a lunge / swoop / spit / summon.
func telegraph(duration: float) -> void:
	_tele_t = duration
	_tele_clock = 0.0


## True when walking `dir` would step off the ground span (needs `layout`).
func ledge_ahead(dir: int) -> bool:
	if layout == null or not is_on_floor():
		return false
	return layout.ground_top(global_position.x) != INF \
			and layout.ground_top(global_position.x + float(dir) * 48.0) == INF


## Ask the spawner for another enemy. Returns it, or null if it could not be made.
func summon(enemy_id: String, at: Vector2) -> Enemy:
	if summoner.is_valid():
		return summoner.call(enemy_id, at, self) as Enemy
	return null


# --- combat ---------------------------------------------------------------

## Shots call this. tags_bonus is {tag: multiplier} (e.g. garlic vs "aswang").
func hit(amount: int, tags_bonus: Dictionary = {}) -> void:
	if dead or invulnerable or _rise_t > 0.0:
		return
	var dmg := float(amount)
	for t in tags:
		if tags_bonus.has(t):
			dmg *= float(tags_bonus[t])
	hp -= maxi(1, roundi(dmg))
	hp_changed.emit(maxi(hp, 0), max_hp)
	if hp <= 0:
		_die()
	else:
		rig.play("hurt")
		Audio.sfx("hit")


## Optional shot knockback; bosses (heavy) shrug it off.
func knockback(vx: float) -> void:
	if dead or max_hp >= HEAVY_HP:
		return
	_knock_t = KNOCK_TIME
	velocity.x = vx


## Silent removal (arena restart, boss death): no kill credit, no drops.
func remove_silently() -> void:
	dead = true
	remove_from_group(GROUP)
	queue_free()


func _die() -> void:
	dead = true
	remove_from_group(GROUP)
	collision_layer = 0
	collision_mask = 0
	_contact.set_deferred("monitoring", false)
	velocity = Vector2.ZERO
	_tele_t = 0.0
	_die_t = DIE_TIME
	rig.play("die")
	if Game.run != null:
		Game.run.add_kill(id)
	if randf() < float(def.get("coin_chance", 0.0)):
		dropped.emit("coin", global_position + Vector2(0.0, -30.0))
	died.emit(self)


# --- loop -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if dead:
		_die_t -= delta
		if _die_t <= 0.0:
			queue_free()
		return
	recoil_t = maxf(recoil_t - delta, 0.0)
	if _rise_t > 0.0:
		_tick_rise(delta)
		return
	if _knock_t > 0.0:
		_knock_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
	elif brain != null and hero != null and is_instance_valid(hero):
		brain.tick(self, hero, delta)
	if not flying:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	move_and_slide()
	_touch_hero()
	_cull()


func _process(delta: float) -> void:
	if dead:
		return
	if _tele_t > 0.0:
		_tele_t -= delta
		_tele_clock += delta
		# Pulse white; this runs after RigAnimator (process_priority) so it wins.
		rig.set_flash(0.85 if int(_tele_clock * 18.0) % 2 == 0 else 0.25)


func _tick_rise(delta: float) -> void:
	_rise_t -= delta
	global_position.y -= RISE_DEPTH / RISE_TIME * delta
	if _rise_t <= 0.0:
		_rise_t = 0.0
		collision_layer = _rise_layer
		collision_mask = _rise_mask
		_contact.monitoring = true
		velocity = Vector2.ZERO


func _touch_hero() -> void:
	if contact_damage <= 0.0:
		return
	for b in _contact.get_overlapping_bodies():
		if b.has_method("take_hit") and not bool(b.get("dead")):
			var was_safe: bool = float(b.get("invuln")) <= 0.0
			b.take_hit(contact_damage, global_position.x)
			if was_safe:
				recoil_t = HIT_RECOIL


## Enemies that fall in a gap or are left far behind the camera just go away.
func _cull() -> void:
	if global_position.y > StageLayout.KILL_PLANE_Y + 150.0:
		remove_silently()
		return
	if camera != null and not has_meta("wave_arena") \
			and global_position.x < camera.global_position.x - get_viewport_rect().size.x * 0.5 - CULL_BEHIND:
		remove_silently()
