class_name Npc
extends Node3D
## A barrio villager the hero can talk to.

const RANGE := 2.6

var npc_id := ""
var def: Dictionary
var _idle_line := 0


static func spawn(parent: Node3D, id: String) -> Npc:
	var n := Npc.new()
	n.npc_id = id
	n.def = Db.npcs()[id]
	n.position = Vector3(n.def.pos[0], 0, n.def.pos[1])
	parent.add_child(n)
	return n


func _ready() -> void:
	var model := Models.instance(def.model)
	model.scale = Vector3.ONE * float(def.get("scale", 1.0))
	add_child(model)
	Models.hide_meshes(model, def.get("hide_meshes", []))
	Models.apply_tint(model, Db.hex_color(def.get("tint", "#ffffff")))
	var p := Models.anim_player(model)
	if p != null:
		Models.loop_animations(p)
		p.play("Idle")
	rotation.y = PI # face the field
	Models.add_box_collider(self, global_position + Vector3(0, 1, 0), Vector3(0.9, 2, 0.9))
	var l := Label3D.new()
	l.text = "%s\n%s" % [def.name, def.role]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 32
	l.pixel_size = 0.01
	l.outline_size = 8
	l.modulate = UiKit.TEXT
	l.position = Vector3(0, 2.6, 0)
	if Fx.font() != null:
		l.font = Fx.font()
	add_child(l)


func idle_scene() -> Dictionary:
	var lines: Array = def.get("idle_lines", [])
	if lines.is_empty():
		return {}
	var text: String = lines[_idle_line % lines.size()]
	_idle_line += 1
	return {"id": "", "lines": [{"speaker": def.name, "portrait": npc_id, "text": text}]}
