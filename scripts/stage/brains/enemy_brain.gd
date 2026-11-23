class_name EnemyBrain
extends Node
## Base for enemy brains: a child Node of an Enemy that is ticked every physics frame
## (only while the enemy is alive, not rising and not knocked back). It steers by
## setting enemy.velocity / enemy.face_toward() / enemy.play(); Enemy moves the body.


func tick(_enemy: Enemy, _hero: Node2D, _delta: float) -> void:
	pass
