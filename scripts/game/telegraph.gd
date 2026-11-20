class_name Telegraph
extends MeshInstance3D
## A red warning disc that fills over `time`, then calls back and disappears. Every big
## boss hit shows one first, so the player can dodge out of it.

const SHADER := preload("res://assets/shaders/telegraph.gdshader")

var _mat: ShaderMaterial


static func spawn(parent: Node, at: Vector3, radius: float, time: float, on_done: Callable) -> Telegraph:
	var t := Telegraph.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	t.mesh = quad
	t._mat = ShaderMaterial.new()
	t._mat.shader = SHADER
	t.material_override = t._mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.position = Vector3(at.x, 0.06, at.z)
	parent.add_child(t)
	var tw := t.create_tween()
	tw.tween_method(func(v: float): t._mat.set_shader_parameter("fill", v), 0.0, 1.0, time)
	tw.tween_callback(func():
		if on_done.is_valid():
			on_done.call()
		t.queue_free())
	return t
