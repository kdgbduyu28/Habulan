class_name StandingStone
extends StaticBody3D
## A carved stone in the Tikbalang's arena (marker `standing_stone`). A charge that ends at one
## stuns him, whoever is fighting. It shakes and sheds dust; it never breaks.

var marker_id := ""

var _model: MeshInstance3D = null


func setup(m: Dictionary) -> void:
	marker_id = str(m.get("id", ""))
	add_to_group("standing_stone")
	collision_layer = 1
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.75
	cyl.height = 3.0
	cs.shape = cyl
	cs.position.y = 1.5
	add_child(cs)
	_model = MeshInstance3D.new()
	_model.mesh = Landmarks.mesh("menhir", Color.WHITE)
	_model.rotation.y = float(hash(marker_id) % 628) * 0.01
	add_child(_model)


func struck() -> void:
	Audio.sfx_at("slam", global_position, 0.9, 4.0)
	Audio.sfx_at("pebbles", global_position, 0.8, 3.0)
	if not is_inside_tree():
		return
	var tw := create_tween()
	for a: float in [0.07, -0.05, 0.03, 0.0]:
		tw.tween_property(_model, "rotation:z", a, 0.07)
