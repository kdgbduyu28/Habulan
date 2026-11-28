class_name TeksKit
extends HeroKit
## Boy Teks: playing cards and four spells paid for with focus (Vitals.focus).
## Light: card -> card -> a 3-card fan (ComboChain). Heavy: a fan of `fan_count` cards for
## `heavy_cost` stamina. Guard/Aim casts the current spell:
##   reveal (on press): every "hidden" node and every enemy within `reveal_radius` m gets
##     reveal(`reveal_time`);
##   spark: a tap fires at the lock target or straight ahead; a hold aims like Nene's slingshot
##     and fires on release (Light while aiming fires at once);
##   gust (on press): every enemy-side Hurtbox owner and light PushableBlock in a `gust_deg`
##     cone out to `gust_range` m (damage 0, knock `gust_knock`; light blocks get pushed);
##   ward (on press): a translucent purple sphere for `ward_time` s; hits are blocked, free.
## Skill: next spell. Too little focus: nothing is cast, nothing is spent, `focus_short` fires.

signal focus_short(spell: String)
signal spell_changed(spell: String)
signal spell_cast(spell: String)

const BUFFER_WINDOW := 0.12
const TAP_TIME := 0.2
const CARD_HAND := Vector3(0.0, 0.9, 0.0)
const PURPLE := Color("#6b3fa0")
const SPELL_COST_DEFAULTS := {"reveal": 20.0, "spark": 15.0, "gust": 15.0, "ward": 25.0}
## The cast sound ("spell") is pitched per spell so each one reads apart.
const SPELL_PITCH := {"reveal": 0.8, "spark": 1.2, "gust": 0.9, "ward": 0.7}

var spells := Cycler.new(PackedStringArray(["reveal", "spark", "gust", "ward"]))
## The cards of the most recent throw (tests and the HUD read them); entries may be freed.
var last_cards: Array[Projectile] = []
## The most recent spark; may already be freed.
var last_spark: Projectile = null

var _chain := ComboChain.new()
var _clock := 0.0
var _busy_t := 0.0
var _buffer := ""
var _aim_down := false
var _aim_t := 0.0
var _aiming := false
var _spark_hold := false
var _rearmed := false
var _ward_t := 0.0

var _ward: MeshInstance3D = null
var _cards_prop: Node3D = null
var _tween: Tween = null


func setup(p_hero: Hero, p_stats: Dictionary) -> void:
	super.setup(p_hero, p_stats)
	_build_props()
	_build_ward()


## A fan of three cards in the right hand, a purple cape slab on the back and a red cap brim.
func _build_props() -> void:
	if hero == null or hero.figure == null:
		return
	var fig := hero.figure
	_cards_prop = Node3D.new()
	_cards_prop.name = "CardFan"
	_cards_prop.position = Vector3(0.38, 0.5, -0.18)
	for i in 3:
		var card := LevelBuilder.box_mesh(Vector3(0.11, 0.16, 0.012), Vector3(0.03 * (i - 1), 0.04, 0.0), Color("#f2efe6"))
		card.rotation = Vector3(0, 0, deg_to_rad(-20.0 * (i - 1)))
		_cards_prop.add_child(card)
	fig.add_child(_cards_prop)
	fig.add_child(LevelBuilder.box_mesh(Vector3(0.46, 0.62, 0.04), Vector3(0, 0.42, 0.28), PURPLE.darkened(0.2)))
	var brim := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.03
	brim.mesh = cm
	brim.position = Vector3(0, 0.7 + Figure.HEAD_RADIUS - 0.08 + 0.14, -0.06)
	brim.material_override = Toon.material(Color("#c8372d"))
	fig.add_child(brim)


func _build_ward() -> void:
	_ward = MeshInstance3D.new()
	_ward.name = "Ward"
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.8
	_ward.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(PURPLE, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ward.material_override = mat
	_ward.position = Vector3(0, 0.6, 0)
	_ward.visible = false
	add_child(_ward)


func _exit_tree() -> void:
	if _tween != null:
		_tween.kill()


# --- state ----------------------------------------------------------------------------------


func busy() -> bool:
	return _busy_t > 0.0


func is_aiming() -> bool:
	return _aiming


func current_spell() -> String:
	return spells.current()


func ward_active() -> bool:
	return _ward_t > 0.0


## Focus cost of a spell (kit_stats `<spell>_cost`).
func spell_cost(spell: String) -> float:
	return stat(spell + "_cost", float(SPELL_COST_DEFAULTS.get(spell, 0.0)))


func button_labels() -> Dictionary:
	return {"guard": "Cast", "skill": "Spell"}


func _physics_process(delta: float) -> void:
	_clock += delta
	if _ward_t > 0.0:
		_ward_t = maxf(0.0, _ward_t - delta)
		if _ward_t <= 0.0 and _ward != null:
			_ward.visible = false
	if hero == null:
		return
	if _aim_down and _spark_hold:
		_aim_t += delta
		if not _aiming and _aim_t >= TAP_TIME:
			_aiming = true
	if _busy_t > 0.0 and _interrupted():
		_cancel_action()
		return
	if _busy_t > 0.0:
		_busy_t = maxf(0.0, _busy_t - delta)
		if _busy_t <= 0.0:
			_run_buffer()


func _interrupted() -> bool:
	match hero.state:
		Hero.State.HURT, Hero.State.DODGE, Hero.State.DEAD, Hero.State.LEDGE, Hero.State.LADDER, Hero.State.PUSH:
			return true
	return false


func _cancel_action() -> void:
	_busy_t = 0.0
	_buffer = ""
	if _tween != null:
		_tween.kill()
		_tween = null
	_rest_pose()


func _run_buffer() -> void:
	var b := _buffer
	_buffer = ""
	match b:
		"light":
			light()
		"heavy":
			heavy()


func _defer(kind: String) -> bool:
	if _busy_t <= 0.0:
		return false
	if _busy_t <= BUFFER_WINDOW:
		_buffer = kind
	return true


# --- cards ----------------------------------------------------------------------------------


func light() -> void:
	if hero == null:
		return
	if _aiming and _spark_hold:
		# Fire the held spark now; the release that follows fires nothing.
		_spark_hold = false
		_aiming = false
		_fire_spark(aim_dir(_origin(), true))
		return
	if _defer("light"):
		return
	var step := _chain.press(_clock)
	_throw(3 if step == 3 else 1, "fan3" if step == 3 else "card%d" % step)


func heavy() -> void:
	if hero == null or _aiming:
		return
	if _defer("heavy"):
		return
	if not hero.vitals.spend(stat("heavy_cost", 20.0)):
		return
	_chain.reset()
	_throw(int(stat("fan_count", 5.0)), "fan")


## Throws `count` cards spread evenly over `fan_deg` (one card goes straight at the aim).
func _throw(count: int, pose: String) -> void:
	var level := hero.get_parent()
	if level == null:
		return
	var from := _origin()
	var base := aim_dir(from, false)
	var spread := deg_to_rad(stat("fan_deg", 30.0))
	last_cards.clear()
	var volley_hit := {}  # one card per target per fan
	for i in count:
		var ang := 0.0
		if count > 1:
			ang = -spread * 0.5 + spread * float(i) / float(count - 1)
		var d := base.rotated(Vector3.UP, ang)
		var info := HitInfo.new()
		info.team = "hero"
		info.source = "card"
		info.damage = out_damage(int(stat("card_damage", 7.0)))
		info.stagger = int(stat("card_stagger", 5.0))
		var p := _projectile("Card", info, d, stat("card_speed", 20.0), stat("card_range", 4.0))
		p.shared_hit = volley_hit
		var mi := LevelBuilder.box_mesh(Vector3(0.14, 0.02, 0.2), Vector3.ZERO, Color("#f2efe6"))
		p.add_visual(mi)
		level.add_child(p)
		p.global_position = from
		last_cards.append(p)
	_busy_t = stat("card_time", 0.3)
	_play_pose(pose, _busy_t)
	Audio.sfx("card", 1.25)


func _origin() -> Vector3:
	return HeroKit.clear_spawn(hero, hero.global_position + CARD_HAND, hero_forward() * 0.4)


func _projectile(n: String, info: HitInfo, d: Vector3, spd: float, rng: float) -> Projectile:
	var p := Projectile.new()
	p.name = n
	p.info = info
	p.dir = d
	p.team = "hero"
	p.speed = spd
	p.max_range = rng
	p.radius = 0.2
	return p


# --- spells ---------------------------------------------------------------------------------


func skill() -> void:
	spell_changed.emit(spells.next())


## Guard and aim are the same button for Teks: both cast.
func guard(on: bool, fresh_press := true) -> void:
	aim(on, fresh_press)


## A fresh press casts reveal, gust and ward at once. Spark: the press starts a hold (only with
## enough focus); the release fires it, along the camera aim when it was held past TAP_TIME.
## `fresh_press` false is the Hero re-asserting a button still held after a forced release
## (dodge, hurt, climb, push): instant spells are not cast again, and a re-armed spark only
## fires on release once it is back in aim mode (never as a tap).
func aim(on: bool, fresh_press := true) -> void:
	if on:
		if _aim_down:
			return
		_aim_down = true
		_aim_t = 0.0
		_aiming = false
		_spark_hold = false
		_rearmed = not fresh_press
		var sp := spells.current()
		if sp == "spark":
			_spark_hold = _has_focus(sp)
		elif fresh_press:
			cast_spell(sp)
		return
	if not _aim_down:
		return
	var held := _spark_hold
	var aimed := _aiming
	var rearmed := _rearmed
	_aim_down = false
	_aiming = false
	_spark_hold = false
	_rearmed = false
	_aim_t = 0.0
	if held and (aimed or not rearmed):
		_fire_spark(aim_dir(_origin(), aimed))


## Drops a held spark without firing (hurt, dodge, climb, pick-up).
func cancel_aim() -> void:
	_rearmed = false
	_aim_down = false
	_aiming = false
	_spark_hold = false
	_aim_t = 0.0


## Casts `spell` now (spark fires a quick shot). Returns false when focus is short.
func cast_spell(spell: String) -> bool:
	if hero == null:
		return false
	match spell:
		"reveal":
			if not _pay(spell):
				return false
			_reveal()
		"gust":
			if not _pay(spell):
				return false
			_gust()
		"ward":
			if not _pay(spell):
				return false
			_ward_t = stat("ward_time", 3.0)
			if _ward != null:
				_ward.visible = true
		"spark":
			return _fire_spark(aim_dir(_origin(), false))
		_:
			return false
	spell_cast.emit(spell)
	_play_pose("cast", 0.2)
	Audio.sfx("spell", float(SPELL_PITCH.get(spell, 1.0)))
	return true


## True (with no change) when there is focus for `spell`; otherwise emits focus_short.
func _has_focus(spell: String) -> bool:
	var f: Focus = hero.vitals.focus if hero != null else null
	if f != null and f.can_spend(spell_cost(spell)):
		return true
	focus_short.emit(spell)
	return false


## Spends the focus for `spell`, or emits focus_short and spends nothing.
func _pay(spell: String) -> bool:
	if not _has_focus(spell):
		return false
	return hero.vitals.focus.spend(spell_cost(spell))


func _reveal() -> void:
	var r := stat("reveal_radius", 8.0)
	var secs := stat("reveal_time", 10.0)
	var at := hero.global_position
	for group in ["hidden", "enemies"]:
		for n in hero.get_tree().get_nodes_in_group(group):
			if n is Node3D and n.has_method("reveal") and _within(n as Node3D, at, r):
				n.call("reveal", secs)


## Distance check against the node, or any of a HiddenPlatform's cells.
func _within(n: Node3D, at: Vector3, r: float) -> bool:
	if n is HiddenPlatform and hero.layout != null:
		for c in (n as HiddenPlatform).cells:
			var p := hero.layout.world_pos(float(c.x), float(c.y), float((n as HiddenPlatform).h))
			if p.distance_to(at) <= r:
				return true
	return n.global_position.distance_to(at) <= r


func _in_cone(p: Vector3, at: Vector3, fwd: Vector3, r: float, half_deg: float) -> bool:
	var d := p - at
	d.y = 0.0
	if d.length() > r:
		return false
	if d.length() < 0.01:
		return true
	return rad_to_deg(fwd.angle_to(d)) <= half_deg


func _gust() -> void:
	var at := hero.global_position
	var fwd := hero_forward()
	var r := stat("gust_range", 4.0)
	var half := stat("gust_deg", 60.0) * 0.5
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = r
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.8, 0))
	q.collision_mask = Hurtbox.LAYER_ENEMY_HIT
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var done: Dictionary = {}
	for res in hero.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hb := res.get("collider") as Hurtbox
		if hb == null or hb.owner_node == null or done.has(hb.owner_node):
			continue
		done[hb.owner_node] = true
		var o := hb.owner_node
		if not (o is Node3D) or not o.has_method("take_hit"):
			continue
		var p := (o as Node3D).global_position
		if not _in_cone(p, at, fwd, r + 0.5, half):
			continue
		var away := p - at
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else fwd
		var info := HitInfo.new()
		info.team = "hero"
		info.source = "spell"
		info.element = "gust"
		info.damage = 0
		info.stagger = 0
		info.from_pos = at
		info.knock = away * stat("gust_knock", 8.0)
		o.take_hit(info)
		Feedback.hero_hit(o, info, Feedback.hit_point(o, p))
	for n in hero.get_tree().get_nodes_in_group("pushable"):
		var b := n as PushableBlock
		if b == null or b.weight != "light" or not b.is_inside_tree():
			continue
		if not _in_cone(b.global_position, at, fwd, r, half):
			continue
		var d := b.global_position - at
		var axis := Vector3i.ZERO
		if absf(d.x) >= absf(d.z):
			axis.x = 1 if d.x > 0.0 else -1
		else:
			axis.z = 1 if d.z > 0.0 else -1
		if hero.layout != null:
			b.try_push(axis, false, hero.layout)


## Fires the spark spell along `d`. False (nothing spent) when focus is short.
func _fire_spark(d: Vector3) -> bool:
	var level := hero.get_parent() if hero != null else null
	if level == null or not _pay("spark"):
		return false
	var info := HitInfo.new()
	info.team = "hero"
	info.source = "spell"
	info.element = "spark"
	info.damage = out_damage(int(stat("spark_damage", 14.0)))
	info.stagger = int(stat("spark_stagger", 10.0))
	var p := _projectile("Spark", info, d, stat("spark_speed", 16.0), stat("spark_range", 10.0))
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = Toon.material(Color("#ff9a3c"), false, Color("#ff9a3c"))
	p.add_visual(mi)
	var from := _origin()
	level.add_child(p)
	p.global_position = from
	last_spark = p
	spell_cast.emit("spark")
	_play_pose("cast", 0.2)
	Audio.sfx("spell", float(SPELL_PITCH.get("spark", 1.0)))
	return true


func on_hit(info: HitInfo) -> String:
	if ward_active() and not (info != null and info.unblockable):
		return "block"  # unblockable hits go through the ward
	_cancel_action()
	return "none"


# --- placeholder poses ------------------------------------------------------------------------


func _rest_pose() -> void:
	if _cards_prop != null:
		_cards_prop.position = Vector3(0.38, 0.5, -0.18)
		_cards_prop.rotation = Vector3.ZERO


func _play_pose(pose: String, time: float) -> void:
	if hero == null or hero.figure == null or _cards_prop == null:
		return
	if _tween != null:
		_tween.kill()
	_rest_pose()
	_tween = create_tween()
	match pose:
		"cast":
			_tween.tween_property(_cards_prop, "position:y", 0.8, time * 0.5)
			_tween.tween_property(_cards_prop, "position:y", 0.5, time * 0.5)
		_:
			_tween.tween_property(_cards_prop, "position:z", -0.5, time * 0.4)
			_tween.tween_property(_cards_prop, "position:z", -0.18, time * 0.4)
	_tween.tween_callback(_rest_pose)
