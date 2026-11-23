class_name CrawlerBrain
extends EnemyBrain
## Ground runner: chases, and inside lunge_range winds up (white flash), lunges, then
## pauses on landing. Stops at ledges instead of walking into gaps. The Matriarch extends this.

enum Phase { CHASE, WINDUP, LUNGE, RECOVER }

const WINDUP_TIME := 0.35
const LUNGE_TIME := 0.45
const RECOVER_TIME := 0.55
const LUNGE_HOP := -240.0

var phase := Phase.CHASE
var _t := 0.0
var _cd := 0.6
var _dir := 1


func tick(enemy: Enemy, hero: Node2D, delta: float) -> void:
	_cd -= delta
	var dx := hero.global_position.x - enemy.global_position.x
	match phase:
		Phase.CHASE:
			_dir = 1 if dx >= 0.0 else -1
			enemy.face_dir(_dir)
			if enemy.ledge_ahead(_dir):
				enemy.velocity.x = 0.0
				enemy.play("idle")
			else:
				enemy.velocity.x = float(_dir) * enemy.speed
				enemy.play("run")
			var rng := float(enemy.def.get("lunge_range", 300.0))
			if absf(dx) <= rng and _cd <= 0.0 and enemy.is_on_floor():
				phase = Phase.WINDUP
				_t = WINDUP_TIME
				enemy.telegraph(WINDUP_TIME)
		Phase.WINDUP:
			enemy.velocity.x = 0.0
			enemy.play("idle")
			_dir = 1 if dx >= 0.0 else -1
			enemy.face_dir(_dir)
			_t -= delta
			if _t <= 0.0:
				phase = Phase.LUNGE
				_t = LUNGE_TIME
				enemy.velocity = Vector2(float(_dir) * float(enemy.def.get("lunge_speed", 420.0)), LUNGE_HOP)
				enemy.play("jump")
		Phase.LUNGE:
			enemy.velocity.x = float(_dir) * float(enemy.def.get("lunge_speed", 420.0))
			_t -= delta
			if _t <= 0.0:
				phase = Phase.RECOVER
				_t = RECOVER_TIME
				_cd = float(enemy.def.get("lunge_cd", 2.0))
				enemy.velocity.x = 0.0
				enemy.play("idle")
		Phase.RECOVER:
			enemy.velocity.x = 0.0
			_t -= delta
			if _t <= 0.0:
				phase = Phase.CHASE
