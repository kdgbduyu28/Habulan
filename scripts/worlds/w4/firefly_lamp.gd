class_name FireflyLamp
extends Node3D
## A woven lamp on a bent sapling (marker `firefly_lamp`: `path` [[col, row], ...], `lit`, `quest`, `target`).
## Fireflies move in when a hero comes near or strikes it. Lit, it shines `light_radius` metres,
## strings fireflies along `path` to show the way on, and is a puzzle source.

signal active_changed(on: bool)

const WAKE := 2.3
const DARK := Color("#5a5040")

var marker_id := ""
var quest := ""
var target := ""
var light_radius := 7.0

var _lit := false
var _cage: MeshInstance3D = null
var _light: OmniLight3D = null
var _swarm: MultiMeshInstance3D = null
var _trail: MultiMeshInstance3D = null
var _k := 0.0


func setup(l: LevelLayout, m: Dictionary, pos: Vector3) -> void:
	marker_id = str(m.get("id", ""))
	quest = str(m.get("quest", ""))
	target = str(m.get("target", ""))
	light_radius = float(m.get("radius", 7.0))
	add_to_group("firefly_lamp")
	var pen := MeshPen.new()
	pen.tube([Vector3(-0.35, -0.1, 0), Vector3(-0.42, 1.2, 0), Vector3(-0.2, 2.15, 0), Vector3(0.12, 2.3, 0), Vector3(0.2, 2.12, 0)], 0.09, 0.03, 5, WoodLook.BARK_PALE)
	for i in 4:
		var a := TAU * float(i) / 4.0
		pen.tube([Vector3(-0.35 + cos(a) * 0.1, 0.25, sin(a) * 0.1), Vector3(-0.35 + cos(a) * 0.4, -0.06, sin(a) * 0.4)], 0.06, 0.03, 4, WoodLook.BARK)
	for i in 3:
		pen.leaf(Vector3(-0.3, 1.9, 0), TAU * float(i) / 3.0, 0.4, 0.16, 0.12, 0.2, WoodLook.HIGH, 1, 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.1))
	add_child(mi)
	_cage = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.56
	sm.radial_segments = 8
	sm.rings = 5
	_cage.mesh = sm
	_cage.position = Vector3(0.2, 1.84, 0)
	add_child(_cage)
	var near := PackedVector3Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		near.append(Vector3(0.2 + cos(a) * 0.7, 1.4 + 0.12 * float(i % 6), sin(a) * 0.7))
	_swarm = WoodLook.fireflies(near, 0.24)
	add_child(_swarm)
	var way := PackedVector3Array()
	var from := Vector3(0, 1.0, 0)
	for c: Variant in m.get("path", []):
		var to := l.world_pos(int(c[0]), int(c[1]), float(LevelBuilder.floor_height(l.cell_at(int(c[0]), int(c[1]))))) - pos + Vector3.UP
		var n := maxi(1, int(from.distance_to(to) / 0.8))
		for i in n:
			way.append(from.lerp(to, float(i) / float(n)) + Vector3(0, 0.25 * sin(float(i) * 1.7), 0))
		from = to
	if not way.is_empty():
		_trail = WoodLook.fireflies(way, 0.3, 0.25)
		add_child(_trail)
	_light = OmniLight3D.new()
	_light.light_color = Color("#f4f0a0")
	_light.omni_range = light_radius * 1.5
	_light.position = Vector3(0.2, 2.0, 0)
	add_child(_light)
	add_child(LevelBuilder.make_hurtbox(self, Vector3(0.9, 2.3, 0.9), Vector3(0, 1.15, 0)))
	_fade(0.0)
	if bool(m.get("lit", false)):
		_lit = true
		add_to_group("light_source")
		_fade(1.0)


func is_active() -> bool:
	return _lit


func take_hit(_info: HitInfo) -> void:
	light()


func light() -> void:
	if _lit:
		return
	_lit = true
	add_to_group("light_source")
	Audio.sfx_at("firefly", global_position, 1.0, 2.0)
	active_changed.emit(true)
	if target != "":
		SideWork.count(self, quest, target, "The shrine lamp wakes")


func _physics_process(delta: float) -> void:
	if not _lit:
		var hero := Hero.current(get_tree())
		if hero != null and hero.global_position.distance_to(global_position) < WAKE:
			light()
	elif _k < 1.0:
		_fade(minf(1.0, _k + delta / 0.8))


func _fade(k: float) -> void:
	_k = k
	WoodLook.show(_swarm, maxf(k, 0.35))  # a few always linger, so an unlit lamp can be found
	if _trail != null:
		WoodLook.show(_trail, k)
	_light.visible = k > 0.0
	_light.light_energy = 3.0 * k
	_cage.material_override = Toon.material(WoodLook.FIREFLY, false, WoodLook.FIREFLY * 0.9) if k > 0.4 else Toon.material(DARK, true, WoodLook.FIREFLY * 0.12)
