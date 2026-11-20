class_name Chest
extends Node3D
## A chest that opens when the hero walks up: one item (chest loot) + gold.

var dungeon: Dictionary
var opened := false
var gold_chest := false
var _model: Node3D


static func spawn(parent: Node3D, at: Vector3, p_dungeon: Dictionary, p_gold := false) -> Chest:
	var c := Chest.new()
	c.dungeon = p_dungeon
	c.gold_chest = p_gold
	c.position = Vector3(at.x, 0, at.z)
	parent.add_child(c)
	return c


func _ready() -> void:
	var path := RoomBuilder.KIT + ("chest_gold.glb" if gold_chest else "chest.glb")
	_model = Models.instance(path)
	add_child(_model)
	Fx.ring(get_parent(), global_position, 1.5, Color(1, 0.85, 0.4, 0.8), 0.6)


func _physics_process(_delta: float) -> void:
	if opened:
		return
	var hs := get_tree().get_nodes_in_group("hero")
	if hs.is_empty():
		return
	var h: Hero = hs[0]
	if h.global_position.distance_to(global_position) <= 1.8:
		_open(h)


func _open(h: Hero) -> void:
	opened = true
	Audio.sfx("chest", global_position)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.15, 0.9, 1.15), 0.1)
	tw.tween_property(self, "scale", Vector3.ONE, 0.15)
	for lid in _model.find_children("*_lid", "Node3D", true, false):
		create_tween().tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
	var roller := LootRoller.new(Game.rng)
	var item := roller.roll_item("chest", dungeon, h.class_id)
	if item != null:
		LootDrop.spawn(get_parent(), global_position + Vector3(0, 0, 1.2), "item", item)
	LootDrop.spawn(get_parent(), global_position + Vector3(0.8, 0, 0.8), "gold", roller.roll_gold(dungeon, "chest"))
