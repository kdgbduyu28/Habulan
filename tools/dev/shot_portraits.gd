extends SceneTree
## Dev tool: renders a bust of each character that has no drawing on the concept sheets (villagers,
## Ermitanyo, Tao, the small enemies) from its own game model into assets/ui/faces/<id>.png.
##   godot --path . --disable-vsync -s res://tools/dev/shot_portraits.gd -- --test-save
## With `--missing` it only draws the faces that don't exist yet: every enemy, every villager in a
## level whose `look` is in looks.json, and the stone carvings (STATUES).
## Run `godot --headless --import` after it.

const SIZE := 384
## id -> [look, height (m), camera target height, camera distance]
const PEOPLE := {
	"tao": ["tao", 1.1, 0.72, 2.0], "lola_ines": ["villager_a", 1.05, 0.72, 1.7],
	"mang_tonyo": ["villager_b", 1.05, 0.72, 1.7], "aling_rosa": ["villager_c", 1.05, 0.72, 1.7],
}
const ENEMIES: PackedStringArray = ["forest_imp", "root_husk", "root_husk_elite", "shadow_bat",
	"lantern_wisp", "spirit_nest", "burrow_mite", "crystal_beetle", "decoy_spirit", "tunnel_brute",
	"tin_soldier", "workshop_core"]
## Duwende (DuwendeLook.dress keys): the World 2 villagers and their King.
const DUWENDE := {
	"kisap": {"color": "#3a78b8", "vest": "#5a4a30"}, "tanglaw": {"color": "#4f9a4a", "vest": "#4a5a3a"},
	"apo_nuno": {"color": "#d8a93a", "vest": "#6a3a2a", "beard": true}, "mang_pukpok": {"color": "#c8372d", "vest": "#5a4a3a"},
	"aling_luya": {"color": "#d86a8a", "vest": "#7a4a5a", "bun": true}, "lolo_butil": {"color": "#5a7ab8", "vest": "#4a4a5a", "beard": true},
	"tingting": {"color": "#5aa84a", "vest": "#8a6a3a"},
}

## Carvings that speak -> the landmark that stands in for their face.
const STATUES := {"temple_carving": "horse_statue", "burnt_carving": "root_totem", "guardian_memory": "root_totem"}


func _initialize() -> void:
	call_deferred("_go_missing" if OS.get_cmdline_user_args().has("--missing") else "_go")


func _go_missing() -> void:
	for kind in Db.enemies():
		if not _drawn(kind):
			await _enemy(kind)
	for file in DirAccess.get_files_at("res://data/levels"):
		if not file.ends_with(".json"):
			continue
		for m in Db.level(file.get_basename()).get("markers", []):
			var id := str(m.get("npc_id", ""))
			if str(m.get("type", "")) == "npc" and not _drawn(id) and not Db.look(str(m.get("look", ""))).is_empty():
				var fig := Figure.new()
				await _bust(id, fig, func() -> void: fig.setup_model(str(m.look), 1.05), 0.72, 1.7)
	for id in STATUES:
		if not _drawn(id):
			var pen = load("res://scripts/level/mesh_pen.gd").new()
			load("res://scripts/worlds/world_packs.gd").draw_landmark(pen, RandomNumberGenerator.new(), STATUES[id])
			var mi := MeshInstance3D.new()
			mi.mesh = pen.commit(Flora.material(Color.WHITE, 0.6))
			var holder := Node3D.new()
			holder.add_child(mi)
			mi.rotation.y = PI
			await _bust(id, holder, Callable(), 0.0, 0.0)
	quit()


func _drawn(id: String) -> bool:
	return id == "" or FileAccess.file_exists("res://assets/ui/faces/%s.png" % id)


func _enemy(kind: String) -> void:
	var def := Db.enemy(kind)
	var fig := Figure.new()
	await _bust(kind, fig, func() -> void:
		var body := fig.setup_empty(1.0)
		var look = load("res://scripts/level/enemies/looks/enemy_look.gd").for_kind(kind, def)
		body.add_child(look)
		look.build(def, Figure.BASE_HEIGHT)
		look.pose("chase"), 0.0, 0.0)  # awake: a sleeping sentry has no eyes


func _go() -> void:
	for id in PEOPLE:
		var p: Array = PEOPLE[id]
		var fig := Figure.new()
		await _bust(id, fig, func() -> void:
			fig.setup_model(str(p[0]), float(p[1])), float(p[2]), float(p[3]))
	var erm: Node3D = load("res://scripts/lobby3d/campfire.gd").make_ermitanyo()
	# Its own material fades out this close to the camera.
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	(erm.find_child("Beard", true, false) as MeshInstance3D).material_override = plain
	await _bust("ermitanyo", erm, Callable(), 0.68, 1.9)
	for kind in ENEMIES:
		await _enemy(kind)
	for id in DUWENDE:
		var fig := Figure.new()
		await _bust(id, fig, func() -> void:
			var look = load("res://scripts/level/enemies/looks/duwende_look.gd").new()
			fig.setup_empty(1.0).add_child(look)
			look.dress(DUWENDE[id]), 0.76, 1.5)
	var king := Figure.new()
	await _bust("duwende_king", king, func() -> void:
		var look = load("res://scripts/level/enemies/looks/king_look.gd").new()
		king.setup_empty(1.0).add_child(look)
		look.build(Db.enemy("duwende_king"), Figure.BASE_HEIGHT), 0.72, 1.9)
	quit()


## Frames the head (`at_y`, `dist`), or the whole thing when `dist` is 0.
func _bust(id: String, node: Node3D, build: Callable, at_y: float, dist: float) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(SIZE, SIZE)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	sv.add_child(node)
	if build.is_valid():
		build.call()
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_CLEAR_COLOR
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("#a08a98")
	we.environment.ambient_light_energy = 1.0
	sv.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffd2a0")
	key.light_energy = 1.4
	key.rotation_degrees = Vector3(-28.0, 205.0, 0.0)
	sv.add_child(key)
	for i in 6:
		await process_frame
	if dist <= 0.0:
		var box := AABB()
		var first := true
		for m in node.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if not mi.is_visible_in_tree():
				continue
			var b := mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		at_y = box.get_center().y
		dist = maxf(box.size.y, maxf(box.size.x, box.size.z)) / (2.0 * tan(deg_to_rad(15.0))) * 1.0
	var cam := Camera3D.new()
	cam.fov = 30.0
	sv.add_child(cam)
	cam.look_at_from_position(Vector3(-0.35 * dist, at_y + 0.12 * dist, -0.92 * dist), Vector3(0, at_y, 0))
	cam.current = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("res://assets/ui/faces/%s.png" % id)
	print("PORTRAIT ", id)
	sv.queue_free()
