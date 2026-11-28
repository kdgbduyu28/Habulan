class_name ImpLook
extends EnemyLook
## Forest imp: a hunched little body under an oversized head with two horn cones, long ears
## sticking out sideways and glowing amber eyes. Look units: 1.1 tall, nose toward -Z.


func _build(_def: Dictionary) -> void:
	# Hunched body leaning forward, stubby legs and arms.
	_capsule(0.26, 0.62, color, Vector3(0.0, 0.36, 0.02), Vector3(-22.0, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_capsule(0.08, 0.26, accent, Vector3(0.12 * side, 0.11, 0.04))
		_capsule(0.06, 0.32, color.darkened(0.15), Vector3(0.27 * side, 0.36, -0.1), Vector3(-30.0, 0.0, 12.0 * side))
	# The oversized head.
	var head := _pivot("Head", Vector3(0.0, 0.8, -0.1))
	_sphere(0.36, color.lightened(0.08), Vector3.ZERO, head)
	for side: float in [-1.0, 1.0]:
		# Horns: cones tipped outward. +Z rotation moves +Y toward -X.
		_cone(0.06, 0.24, accent, Vector3(0.15 * side, 0.34, 0.02), Vector3(0.0, 0.0, -25.0 * side), head)
		# Long ears straight out to the sides.
		_cone(0.08, 0.36, color, Vector3(0.44 * side, 0.04, 0.02), Vector3(0.0, 0.0, -80.0 * side), head)
		_eye(0.065, EnemyLook.EYE_GLOW, Vector3(0.13 * side, 0.04, -0.32), head)
	# A dark mouth slit.
	_box(Vector3(0.18, 0.035, 0.03), accent, Vector3(0.0, -0.14, -0.33), Vector3.ZERO, head)


func _idle(t: float) -> void:
	super._idle(t)
	_sway.position.y = 0.04 * absf(sin(t * 5.0))  # a twitchy hop
