class_name QueenAttacks
extends RefCounted
## The Aswang Queen's attack patterns (spit fan, summons, dive telegraph line, shriek),
## split from QueenBrain so the brain only holds the state machine.

const SPIT_SPREAD := 0.28
const SPIT_SPEED := 400.0
const SHRIEK_SPEED := 420.0


static func spit_fan(enemy: Enemy, hero: Node2D) -> void:
	var n := maxi(int(enemy.def.get("spit", 5)), 1)
	var from := enemy.global_position + Vector2(0.0, 40.0)
	var base := (hero.global_position + Vector2(0.0, -44.0) - from).angle()
	var spec := {
		"damage": maxi(1, roundi(enemy.contact_damage * 0.7)),
		"speed": SPIT_SPEED, "lifetime": 3.0, "radius": 13.0, "texture_id": "spit",
	}
	for a in QueenMath.fan_angles(base, n, SPIT_SPREAD):
		Projectile.spawn(enemy.get_parent(), from, Vector2.from_angle(a), spec, "enemy")


## Calls her brood. Phase 1: bats from above; phase 2: crawlers from the view edges.
## Returns the new enemies (Enemy.summon refuses when there is no spawner).
static func summon(enemy: Enemy, phase: int, cam: Camera2D) -> Array:
	var out: Array = []
	if phase >= 2:
		var id := str(enemy.def.get("phase2_summon", "crawler"))
		var n := int(enemy.def.get("phase2_summon_count", 2))
		var half := enemy.get_viewport_rect().size.x * 0.5
		var cx := cam.global_position.x if cam != null else enemy.global_position.x
		for i in n:
			var side := -1.0 if i % 2 == 0 else 1.0
			var x := cx + side * (half - 70.0)
			var top := enemy.layout.ground_top(x) if enemy.layout != null else INF
			if top == INF:
				continue
			var c := enemy.summon(id, Vector2(x, top - 4.0))
			if c != null:
				out.append(c)
	else:
		var n := int(enemy.def.get("summon_count", 4))
		for i in n:
			var at := enemy.global_position + Vector2(randf_range(-160.0, 160.0), randf_range(-60.0, 60.0))
			var b := enemy.summon("bat", at)
			if b != null:
				out.append(b)
	return out


## A thin red warning line from `from` along `dir` for `length` px. Caller frees it.
static func telegraph_line(parent: Node, from: Vector2, dir: Vector2, length: float) -> Line2D:
	var l := Line2D.new()
	l.width = 6.0
	l.default_color = Color(1.0, 0.25, 0.3, 0.55)
	l.add_point(from)
	l.add_point(from + dir * length)
	l.z_index = 3
	parent.add_child(l)
	return l


## Phase 2 Shriek: a wave each way from the landing point, hugging the ground.
static func shriek(enemy: Enemy, at_x: float, cam: Camera2D) -> void:
	var top := enemy.layout.ground_top(at_x) if enemy.layout != null else INF
	if top == INF:
		return
	var half := enemy.get_viewport_rect().size.x * 0.5
	var cx := cam.global_position.x if cam != null else at_x
	var dmg := maxf(1.0, enemy.contact_damage * 0.8)
	for d in [-1, 1]:
		Shockwave.spawn(enemy.get_parent(), at_x, top, d, dmg, SHRIEK_SPEED,
			cx - half - 80.0, cx + half + 80.0)
	Audio.sfx("hurt")
