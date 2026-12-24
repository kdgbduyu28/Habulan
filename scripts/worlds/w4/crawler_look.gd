class_name CrawlerLook
extends EnemyLook
## Thorn crawler: four humps of bramble in a row on short legs, spines along the back, a blunt
## head with a red flower on it.

var humps: Array[Node3D] = []


func _build(_def: Dictionary) -> void:
	humps.clear()
	for i in 4:
		var h := _pivot("Hump", Vector3(0, 0.3, -0.36 + 0.3 * float(i)))
		var r := 0.25 - 0.03 * absf(float(i) - 1.2)
		_sphere(r, color if i % 2 else color.lightened(0.1), Vector3.ZERO, h, r * 1.8)
		for k in 3:
			_cone(0.035, 0.26, accent, Vector3(0.12 * float(k - 1), r * 0.95, 0.02), Vector3(14, 0, -28.0 * float(k - 1)), h)
		for s: float in [-1.0, 1.0]:
			_cone(0.035, 0.2, accent, Vector3(r * 0.95 * s, 0.04, 0), Vector3(0, 0, -80.0 * s), h)
			_capsule(0.04, 0.26, color.darkened(0.3), Vector3((r + 0.02) * s, -0.17, 0), Vector3(0, 0, 24.0 * s), h)
		humps.append(h)
	var head := humps[0]
	_sphere(0.18, color.darkened(0.12), Vector3(0, -0.02, -0.24), head, 0.3)
	for s: float in [-1.0, 1.0]:
		_eye(0.045, Color("#ffe05a"), Vector3(0.09 * s, 0.04, -0.39), head)
		_cone(0.03, 0.2, Color("#efe0c0"), Vector3(0.08 * s, -0.1, -0.42), Vector3(-100, 0, 18.0 * s), head)
	for i in 5:
		var a := TAU * float(i) / 5.0
		_sphere(0.05, Color("#e0405a"), Vector3(cos(a) * 0.07, 0.19, -0.2 + sin(a) * 0.07), head, 0.07)
	_sphere(0.045, Color("#ffd86a"), Vector3(0, 0.22, -0.2), head, 0.08)


func _idle(t: float) -> void:
	for i in humps.size():
		humps[i].position.y = 0.3 + 0.05 * sin(t * 6.0 - 1.1 * float(i))
		humps[i].position.x = 0.04 * sin(t * 4.0 - 1.1 * float(i))


## The same stance in every state.
func pose(_p: String) -> void:
	pass
