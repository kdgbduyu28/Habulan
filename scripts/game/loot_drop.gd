class_name LootDrop
extends Node3D
## Something on the floor. Gold and potions fly to the hero when close; gear shows a beam
## in its rarity colour and is picked up by walking over it.

const MAGNET := 2.5
const PICKUP := 1.0

var kind := "gold" # gold / potion / item
var payload: Variant
var _flying := false
var _t := 0.0


static func spawn(parent: Node, at: Vector3, p_kind: String, p_payload: Variant) -> LootDrop:
	var d := LootDrop.new()
	d.kind = p_kind
	d.payload = p_payload
	d.position = Vector3(at.x, 0.0, at.z)
	parent.add_child(d)
	return d


func _ready() -> void:
	match kind:
		"gold":
			_add_mesh(_coin_mesh(), Color("#ffd24a"), Vector3(0, 0.3, 0))
		"potion":
			var s := SphereMesh.new()
			s.radius = 0.22
			s.height = 0.44
			_add_mesh(s, Color("#e0435a"), Vector3(0, 0.35, 0))
		"item":
			var item: Item = payload
			var col := item.color()
			var box := BoxMesh.new()
			box.size = Vector3(0.45, 0.2, 0.45)
			_add_mesh(box, col, Vector3(0, 0.2, 0))
			var beam := CylinderMesh.new()
			beam.top_radius = 0.06
			beam.bottom_radius = 0.12
			beam.height = 3.0 + item.rarity
			var b := _add_mesh(beam, Color(col, 0.45), Vector3(0, beam.height * 0.5, 0))
			(b.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var l := Label3D.new()
			l.text = item.display_name()
			l.modulate = col
			l.outline_size = 8
			l.font_size = 34
			l.pixel_size = 0.01
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.position = Vector3(0, 1.0, 0)
			if Fx.font() != null:
				l.font = Fx.font()
			add_child(l)
	# Pop out of the corpse.
	var tw := create_tween()
	var p := position + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	tw.tween_property(self, "position", p, 0.3).set_ease(Tween.EASE_OUT)


func _coin_mesh() -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.18
	c.bottom_radius = 0.18
	c.height = 0.06
	c.radial_segments = 12
	return c


func _add_mesh(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	add_child(mi)
	return mi


func _physics_process(delta: float) -> void:
	_t += delta
	rotation.y += delta * 1.5
	var hs := get_tree().get_nodes_in_group("hero")
	if hs.is_empty():
		return
	var h: Hero = hs[0]
	if h.dead:
		return
	var d := Vector2(h.global_position.x - global_position.x, h.global_position.z - global_position.z).length()
	if kind == "item":
		if d <= PICKUP and _t > 0.4:
			_collect(h)
		return
	if kind == "potion" and Game.save.potions >= Game.save.potion_slots:
		return
	if d <= MAGNET and _t > 0.3:
		_flying = true
	if _flying:
		global_position = global_position.move_toward(h.global_position, 12.0 * delta)
		if d <= 0.5:
			_collect(h)


func _collect(h: Hero) -> void:
	var hud := _hud()
	match kind:
		"gold":
			var amount := roundi(float(payload) * (1.0 + h.stats.gold_find))
			Game.add_run_gold(amount)
			Audio.sfx("coins", global_position)
		"potion":
			if not Game.add_potion():
				return
			Audio.sfx("potion", global_position)
			if hud != null:
				hud.toast("+1 potion", Color("#ff8a9a"), 1.2)
		"item":
			var item: Item = payload
			if Game.in_run():
				Game.run.items.append(item)
				Game.persist()
			elif not Game.save.stash.add(item):
				if hud != null:
					hud.toast("Bag is full", UiKit.DANGER)
				return
			Audio.sfx("pickup", global_position)
			if hud != null:
				hud.toast("%s %s" % [Item.RARITY_NAMES[item.rarity], item.display_name()], item.color())
	queue_free()


func _hud() -> Hud:
	var hs := get_tree().get_nodes_in_group("hud")
	return hs[0] if not hs.is_empty() else null
