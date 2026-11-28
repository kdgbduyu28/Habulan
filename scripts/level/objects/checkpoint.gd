class_name Checkpoint
extends Area3D
## Touching it (the hero; Level filters the body) makes it the respawn point. Its visual is the
## KayKit candle shrine (build_visual); it lights up via emission and plays a chime the first
## time.

const SHRINE := "halloween/shrine_candles.gltf"
const SHRINE_HEIGHT := 1.35
## The shrine stands where the hero walks (a checkpoint is a trigger on the path), so it is kept
## small and drawn without the outline hull: inside an outline shell the camera sees only black.
const SHRINE_MAX_WIDTH := 1.1

signal reached(body: Node3D)

const COLOR := Color("#e0a526")

var marker_id: String = ""
var active: bool = false

var _shrine: MeshInstance3D = null


## Adds the candle shrine. False when the model is missing (the builder adds its beacon box).
func build_visual() -> bool:
	var m := Kit.model_mesh(SHRINE)
	if m == null:
		return false
	_shrine = MeshInstance3D.new()
	_shrine.name = "Shrine"
	_shrine.mesh = m
	var ab := m.get_aabb()
	var k := minf(SHRINE_HEIGHT / maxf(ab.size.y, 0.01), SHRINE_MAX_WIDTH / maxf(maxf(ab.size.x, ab.size.z), 0.01))
	_shrine.scale = Vector3.ONE * k
	_shrine.material_override = _toon(false)
	add_child(_shrine)
	return true


## The shrine's toon material without an outline, glowing warm once lit.
func _toon(lit: bool) -> ShaderMaterial:
	var src := _shrine.mesh.surface_get_material(0) as ShaderMaterial
	var tex: Texture2D = src.get_shader_parameter("albedo_tex") as Texture2D if src != null else null
	return Toon.textured(tex, Kit.NIGHT_TINT, false, COLOR * 0.6 if lit else Color.BLACK)


## The shrine's mesh node (null when the beacon box stands in).
func shrine() -> MeshInstance3D:
	return _shrine


func _init() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	reached.emit(body)


## Lights the beacon. Returns true the first time (when the chime plays).
func activate() -> bool:
	if active:
		return false
	active = true
	if _shrine != null:
		# The candles (and the shrine round them) glow warm.
		_shrine.material_override = _toon(true)
	for c in get_children():
		if c is MeshInstance3D and c != _shrine:
			(c as MeshInstance3D).material_override = Toon.material(COLOR, true, COLOR)
	Audio.sfx("checkpoint")
	return true
