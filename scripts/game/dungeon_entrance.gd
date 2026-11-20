class_name DungeonEntrance
extends Node3D
## A dungeon's mouth on the overworld. The hero inspects it from the interaction point
## just south of it (toward the barrio).

const N := OverworldBuilder.NAT
const RANGE := 3.4

var dungeon_id := ""
var dungeon: Dictionary


static func spawn(parent: Node3D, id: String) -> DungeonEntrance:
	var e := DungeonEntrance.new()
	e.dungeon_id = id
	e.dungeon = Db.dungeon(id)
	e.position = Vector3(e.dungeon.overworld_pos[0], 0, e.dungeon.overworld_pos[1])
	parent.add_child(e)
	return e


func interact_point() -> Vector3:
	return global_position + Vector3(0, 0, 4.0)


func sealed() -> bool:
	return bool(dungeon.get("sealed", false))


func _ready() -> void:
	var s := OverworldBuilder.PROP_SCALE
	match dungeon.get("entrance", ""):
		"mound":
			Models.prop(OverworldBuilder.nat("decoration/nature/mountain_B"), self, Vector3(0, 0, -1.0), 0.0, s * 0.7, true)
			_mouth(Color("#2a1a10"))
		"cave":
			Models.prop(OverworldBuilder.nat("decoration/nature/mountain_A"), self, Vector3(0, 0, -1.5), 0.0, s * 1.2, true)
			_mouth(Color("#0e1418"))
		"balete":
			var t := Models.prop(OverworldBuilder.nat("decoration/nature/trees_B_large"), self, Vector3.ZERO, 0.0, s * 2.2, true)
			Models.apply_tint(t, Color("#5a7a50"))
			_mouth(Color("#14200f"))
		"church":
			Models.prop(OverworldBuilder.nat("buildings/red/building_church_red"), self, Vector3.ZERO, PI, s * 1.4, true)
		"kapre_tree":
			var t2 := Models.prop(OverworldBuilder.nat("decoration/nature/trees_A_large"), self, Vector3.ZERO, 0.6, s * 3.0, true)
			Models.apply_tint(t2, Color("#3d5a3a"))
		"gate":
			for i in 8:
				var a := TAU * i / 8.0
				Models.prop(OverworldBuilder.nat("decoration/nature/rock_single_" + ["A", "B", "C", "D"][i % 4]), self,
					Vector3(cos(a), 0, sin(a)) * 3.5, a, s * 1.3, true)
			Lighting.torch_light(self, global_position + Vector3(0, 1.5, 0), Color("#ff3a2a"))
			_mouth(Color("#3a0808"))
	if sealed():
		for i in 4:
			Models.prop(OverworldBuilder.nat("decoration/nature/rock_single_" + ["B", "C", "D", "E"][i]), self,
				Vector3(-2.4 + i * 1.6, 0, 2.4), i * 0.7, s * 0.8, false)
	var l := Label3D.new()
	l.text = dungeon.get("name", dungeon_id) + ("\n(sealed)" if sealed() else "\nLv %d" % int(dungeon.recommended_level))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.pixel_size = 0.012
	l.outline_size = 10
	l.modulate = UiKit.MUTED if sealed() else UiKit.ACCENT
	l.position = Vector3(0, 5.5, 2.0)
	if Fx.font() != null:
		l.font = Fx.font()
	add_child(l)


func _mouth(color: Color) -> void:
	Fx.disc(self, global_position + Vector3(0, 0.02, 2.4), 1.4, color, 1.0e9)
