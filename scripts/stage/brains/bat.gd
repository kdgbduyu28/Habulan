class_name BatBrain
extends EnemyBrain
## Swarm flier: homes on the hero's chest in a wobbling line; after biting it flutters
## up and away for a moment, then comes back.

const WOBBLE := 90.0
const WOBBLE_RATE := 5.0
const TURN := 4.0

var _t := randf() * TAU


func tick(enemy: Enemy, hero: Node2D, delta: float) -> void:
	_t += delta * WOBBLE_RATE
	var spd := enemy.speed
	var want: Vector2
	if enemy.recoil_t > 0.0:
		var away := signf(enemy.global_position.x - hero.global_position.x)
		want = Vector2(away if away != 0.0 else 1.0, -0.9).normalized() * spd
	else:
		var to := hero.global_position + Vector2(0.0, -50.0) - enemy.global_position
		want = to.normalized() * spd
		want.y += sin(_t) * WOBBLE
	enemy.velocity = enemy.velocity.lerp(want, minf(1.0, delta * TURN))
	if absf(enemy.velocity.x) > 10.0:
		enemy.face_dir(int(signf(enemy.velocity.x)))
	enemy.play("idle")
