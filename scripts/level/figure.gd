class_name Figure
extends Node3D
## A character visual. Origin at the feet, nose toward -Z. Two modes:
##   - placeholder, setup(color, height): a chibi built from capsules and spheres (enemies);
##   - model, setup_model(look_id, height): a KayKit Adventurers glTF dressed by a look from
##     data/looks.json (hidden parts, part tints, idle clip). Every visible surface gets the toon
##     shader (Toon.textured: palette texture x tint) as a surface override, so material_override
##     (wind-up colours) and material_overlay (Feedback.flash_white) stay free. play(state) runs
##     the named STATES clips; slot(name) gives the hand / head / chest attachments for props.
## Animation is visual only: callers fit clips to their own timers (play_over).

const BASE_HEIGHT := 1.1
const HEAD_RADIUS := 0.28
const MODEL_DIR := "res://assets/models/kaykit/adventurers/"
## KayKit bodies span y 0 -> 2.19 model units (feet to head top, no hat).
const MODEL_HEIGHT := 2.19
## Crouched height factor, at most; a tall figure squashes further to fit the crawl ceiling.
const CROUCH_SCALE := 0.6
const BLEND := 0.12
## State -> KayKit clip name.
const STATES := {
	"idle": "Idle", "walk": "Walking_A", "run": "Running_A",
	"jump": "Jump_Idle", "fall": "Jump_Idle", "land": "Jump_Land",
	"dodge": "Dodge_Forward", "block": "Blocking", "block_hit": "Block_Hit",
	"attack_light": "1H_Melee_Attack_Slice_Horizontal", "attack_heavy": "2H_Melee_Attack_Chop",
	"kick": "Unarmed_Melee_Attack_Kick",
	"throw": "Throw", "aim": "1H_Ranged_Aiming", "shoot": "1H_Ranged_Shoot",
	"cast": "Spellcast_Shoot", "cast_hold": "Spellcasting",
	"hurt": "Hit_A", "death": "Death_A", "cheer": "Cheer", "interact": "Interact",
	"sit": "Sit_Floor_Idle", "climb": "Interact", "push": "Walking_C", "crawl": "Walking_C",
}
## States that repeat until another is requested. The rest play once, then idle.
const LOOPING: PackedStringArray = [
	"idle", "walk", "run", "jump", "fall", "block", "aim", "cast_hold", "sit", "climb", "push", "crawl",
]
## One-shots that hold their last frame instead of returning to idle.
const HOLD: PackedStringArray = ["death"]
## KayKit palettes are an 8 x 4 grid of vertical-gradient tiles, TILE_W x TILE_H pixels each
## at 1024 x 1024 (scaled for other sizes).
const PALETTE_COLS := 8
const PALETTE_ROWS := 4
## How close (0..1 per channel, Euclidean) a pixel must be to a "#from" palette key.
const PALETTE_TOLERANCE := 0.12
## Slot name -> KayKit attachment (bone) name, dots as underscores.
const SLOTS := {"hand_l": "handslot_l", "hand_r": "handslot_r", "head": "head", "chest": "chest"}

## The look this figure wears ("" for a placeholder).
var look_id := ""

var _body: Node3D
var _scale := 1.0
var _crouched := false
var _height := BASE_HEIGHT
var _model: Node3D = null
var _skeleton: Skeleton3D = null
var _player: AnimationPlayer = null
## Clip name -> its full name in the player (library prefix included).
var _clips: Dictionary = {}
var _slots: Dictionary = {}
var _idle_clip := "Idle"
var _state := ""
var _oneshot := false
var _speed := 1.0
var _always := false
## [state, speed] requested before the player was in the tree.
var _pending: Array = []


func setup(color: Color, height := 1.1) -> void:
	_clear()
	_scale = height / BASE_HEIGHT
	_height = height
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body.scale = Vector3.ONE * _scale

	var torso := CapsuleMesh.new()
	torso.radius = 0.26
	torso.height = 0.7
	_add(torso, color, Vector3(0, 0.35, 0))

	var head := SphereMesh.new()
	head.radius = HEAD_RADIUS
	head.height = HEAD_RADIUS * 2.0
	var head_y := 0.7 + HEAD_RADIUS - 0.08
	_add(head, color.lightened(0.15), Vector3(0, head_y, 0))

	var nose := BoxMesh.new()
	nose.size = Vector3(0.1, 0.1, 0.1)
	_add(nose, color.lightened(0.5), Vector3(0, head_y - 0.02, -HEAD_RADIUS))


## An empty figure with the placeholder's body scale (height / BASE_HEIGHT): code-built looks
## (EnemyLook) are added under body() in BASE_HEIGHT units. Returns the body.
func setup_empty(height := 1.1) -> Node3D:
	_clear()
	_scale = height / BASE_HEIGHT
	_height = height
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_body.scale = Vector3.ONE * _scale
	return _body


## Loads the look's KayKit model under the body, scaled so feet to head top is `height`. An
## unknown look or a missing model falls back to the placeholder in `fallback`.
func setup_model(p_look_id: String, height: float, fallback := Color("#8a7a5a")) -> void:
	var look := Db.look(p_look_id)
	var path := MODEL_DIR + str(look.get("model", "")) + ".glb"
	if look.is_empty() or not ResourceLoader.exists(path):
		setup(fallback, height)
		return
	var packed := load(path) as PackedScene
	if packed == null:
		setup(fallback, height)
		return
	_clear()
	look_id = p_look_id
	_height = height
	_scale = height / MODEL_HEIGHT
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_model = packed.instantiate() as Node3D
	if _model == null:
		setup(fallback, height)
		return
	_model.name = "Model"
	_model.scale = Vector3.ONE * _scale
	_model.rotation.y = PI  # KayKit faces +Z; a Figure's nose points toward -Z
	_body.add_child(_model)
	var skels := _model.find_children("*", "Skeleton3D", true, false)
	_skeleton = skels[0] as Skeleton3D if not skels.is_empty() else null
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	_player = players[0] as AnimationPlayer if not players.is_empty() else null
	_dress(look)
	_find_slots()
	if _player != null:
		_player.process_mode = Node.PROCESS_MODE_ALWAYS if _always else Node.PROCESS_MODE_PAUSABLE
		for full in _player.get_animation_list():
			var s := str(full)
			var base := s.get_slice("/", s.get_slice_count("/") - 1)
			if not _clips.has(base) or s == base:
				_clips[base] = s
		_player.animation_finished.connect(_on_clip_finished)
		var want := str(look.get("idle", "Idle"))
		_idle_clip = want if _clips.has(want) else "Idle"
	play("idle")


## Hides the look's `hide` meshes and puts every other surface on the textured toon shader,
## tinted by the look's `tint` map. Names a model doesn't have are skipped.
func _dress(look: Dictionary) -> void:
	var hide: Variant = look.get("hide", [])
	var tints: Variant = look.get("tint", {})
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var mname := str(mi.name)
		if hide is Array and (hide as Array).has(mname):
			mi.visible = false
			continue
		var tint := Color.WHITE
		if tints is Dictionary and (tints as Dictionary).has(mname):
			tint = Db.hex_color(str((tints as Dictionary)[mname]), Color.WHITE)
		for i in mi.get_surface_override_material_count():
			var src := mi.get_active_material(i)
			var tex: Texture2D = null
			if src is BaseMaterial3D:
				tex = recoloured((src as BaseMaterial3D).albedo_texture, look_id, look)
			mi.set_surface_override_material(i, Toon.textured(tex, tint))


static var _recolour_cache: Dictionary = {}


## `tex` recoloured by the look's `palette` map, built once per (texture, look) and cached.
## Keys: "tile:C,R" recolours the whole palette tile at column C, row R (the KayKit gradients
## share colours between tiles, so this is the precise form); "#rrggbb" recolours every pixel
## within PALETTE_TOLERANCE of that colour. Both keep the gradient: each pixel becomes the target
## colour times its brightness relative to the tile (or key colour). No palette, no texture, or
## an image that can't be read returns `tex` unchanged.
static func recoloured(tex: Texture2D, p_look_id: String, look: Dictionary) -> Texture2D:
	var pal: Variant = look.get("palette", {})
	if tex == null or not pal is Dictionary or (pal as Dictionary).is_empty():
		return tex
	var key := "%d|%s" % [tex.get_instance_id(), p_look_id]
	if _recolour_cache.has(key):
		return _recolour_cache[key]
	var src := tex.get_image()
	if src == null or src.is_empty():
		_recolour_cache[key] = tex
		return tex
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	for k: String in pal:
		var to := Db.hex_color(str(pal[k]), Color.WHITE)
		if k.begins_with("tile:"):
			var cr := k.substr(5).split(",")
			if cr.size() != 2:
				continue
			var tw := floori(float(w) / PALETTE_COLS)
			var th := floori(float(h) / PALETTE_ROWS)
			_recolour_rect(data, w, Rect2i(int(cr[0]) * tw, int(cr[1]) * th, tw, th), to)
		elif k.begins_with("#"):
			_recolour_colour(data, Db.hex_color(k, Color.BLACK), to)
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_recolour_cache[key] = out
	return out


static func _luma(r: float, g: float, b: float) -> float:
	return 0.299 * r + 0.587 * g + 0.114 * b


static func _recolour_rect(data: PackedByteArray, w: int, rect: Rect2i, to: Color) -> void:
	var total := 0.0
	var n := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := (y * w + x) * 4
			total += _luma(data[i], data[i + 1], data[i + 2])
			n += 1
	if n == 0:
		return
	var mean := maxf(total / float(n), 1.0)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var i := (y * w + x) * 4
			_put(data, i, to, _luma(data[i], data[i + 1], data[i + 2]) / mean)


static func _recolour_colour(data: PackedByteArray, from: Color, to: Color) -> void:
	var fr := from.r * 255.0
	var fg := from.g * 255.0
	var fb := from.b * 255.0
	var tol := PALETTE_TOLERANCE * 255.0
	var base := maxf(_luma(fr, fg, fb), 1.0)
	for i in range(0, data.size(), 4):
		var dr := data[i] - fr
		var dg := data[i + 1] - fg
		var db := data[i + 2] - fb
		if dr * dr + dg * dg + db * db <= tol * tol:
			_put(data, i, to, _luma(data[i], data[i + 1], data[i + 2]) / base)


static func _put(data: PackedByteArray, i: int, to: Color, k: float) -> void:
	data[i] = clampi(roundi(to.r * 255.0 * k), 0, 255)
	data[i + 1] = clampi(roundi(to.g * 255.0 * k), 0, 255)
	data[i + 2] = clampi(roundi(to.b * 255.0 * k), 0, 255)


## The model's BoneAttachment3D slots; a slot the glb has no attachment for (the Rogue has no
## hat, so no head attachment) gets a new one on the skeleton's bone.
func _find_slots() -> void:
	for n in _model.find_children("*", "BoneAttachment3D", true, false):
		var ba := n as BoneAttachment3D
		var key := str(ba.name).replace(".", "_").to_lower()
		var bone := str(ba.bone_name).replace(".", "_").to_lower()
		for s: String in SLOTS:
			if not _slots.has(s) and (SLOTS[s] == key or SLOTS[s] == bone):
				_slots[s] = ba
	if _skeleton == null:
		return
	for s: String in SLOTS:
		if _slots.has(s):
			continue
		var want: String = SLOTS[s]
		var bone_name := ""
		for candidate in [want, want.replace("_", ".")]:
			if _skeleton.find_bone(candidate) >= 0:
				bone_name = candidate
				break
		if bone_name == "":
			continue
		var ba := BoneAttachment3D.new()
		ba.name = want
		ba.bone_name = bone_name
		_skeleton.add_child(ba)
		_slots[s] = ba


func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_body = null
	_model = null
	_skeleton = null
	_player = null
	_clips = {}
	_slots = {}
	_idle_clip = "Idle"
	_state = ""
	_oneshot = false
	_speed = 1.0
	_pending = []
	_crouched = false
	look_id = ""


func body() -> Node3D:
	return _body


## True when a KayKit model backs this figure.
func is_model() -> bool:
	return _model != null


## The model's AnimationPlayer (null for a placeholder).
func anim_player() -> AnimationPlayer:
	return _player


## The model's skeleton (null for a placeholder).
func skeleton() -> Skeleton3D:
	return _skeleton


## The model root under the body (null for a placeholder): scale height / MODEL_HEIGHT.
func model_root() -> Node3D:
	return _model


## "hand_l", "hand_r", "head" or "chest": the KayKit BoneAttachment3D. Placeholders (and a slot
## the model lacks) return the figure itself.
func slot(slot_name: String) -> Node3D:
	if _model == null:
		return self
	var s: Variant = _slots.get(slot_name)
	return s if s is Node3D and is_instance_valid(s) else self


## Feet-to-head-top height as drawn now (crouch included).
func visual_height() -> float:
	if _body == null:
		return 0.0
	if _model != null:
		return MODEL_HEIGHT * _model.scale.y * _body.scale.y
	return BASE_HEIGHT * _body.scale.y


func set_crouch(on: bool) -> void:
	if _body == null or on == _crouched:
		return
	_crouched = on
	if _model != null:
		var k := minf(CROUCH_SCALE, (Kit.CRAWL_CEILING - 0.1) / maxf(_height, 0.01))
		_body.scale = Vector3(1.0, k if on else 1.0, 1.0)
		return
	_body.scale = Vector3(_scale, _scale * (0.6 if on else 1.0), _scale)


## Lobby figures keep animating while the tree is paused (dialogue); level figures freeze.
func set_anim_always(on: bool) -> void:
	_always = on
	process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	if _player != null:
		_player.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_PAUSABLE


# --- animation states ---------------------------------------------------------------------------

## The state last requested (an unknown one counts as "idle"); "" for a placeholder.
func state() -> String:
	return _state


## True while a one-shot (attack, hurt, dodge...) is playing; locomote() waits for it.
func busy_anim() -> bool:
	return _oneshot


## The full clip name a state plays. Unknown states and missing clips fall back to the idle clip.
func clip_for(p_state: String) -> String:
	var c := _idle_clip if p_state == "idle" else str(STATES.get(p_state, _idle_clip))
	if _clips.has(c):
		return _clips[c]
	return str(_clips.get(_idle_clip, _clips.get("Idle", "")))


## The full name of this look's idle clip.
func idle_clip() -> String:
	return clip_for("idle")


## Length in seconds of the clip `p_state` plays (0 without a model).
func clip_length(p_state: String) -> float:
	if _player == null:
		return 0.0
	var c := clip_for(p_state)
	if c == "" or not _player.has_animation(c):
		return 0.0
	return _player.get_animation(c).length


## Plays `p_state`. A looping state already playing carries on; a one-shot restarts. Unknown
## states play idle. No-op on a placeholder.
func play(p_state: String, speed := 1.0) -> void:
	if _player == null:
		return
	if not STATES.has(p_state):
		p_state = "idle"
	var clip := clip_for(p_state)
	if clip == "":
		return
	var looping := LOOPING.has(p_state)
	if not _player.is_inside_tree():
		_state = p_state
		_oneshot = not looping
		_speed = speed
		_pending = [p_state, speed]  # played once the figure enters the tree
		return
	_pending = []  # a request in the tree supersedes one queued before it
	if looping and p_state == _state and _player.is_playing() and _player.current_animation == clip:
		return
	_state = p_state
	_oneshot = not looping
	_speed = maxf(speed, 0.01)
	var same := _player.current_animation == clip
	_player.play(clip, BLEND, _speed)
	if same:
		_player.seek(0.0, true)


## Plays a one-shot stretched to last `seconds` (the caller's gameplay timer).
func play_over(p_state: String, seconds: float) -> void:
	var length := clip_length(p_state)
	play(p_state, length / seconds if seconds > 0.0 and length > 0.0 else 1.0)


## A looping locomotion state (Hero / HeroAnim): ignored while a one-shot plays or a held
## one-shot (death) is showing.
func locomote(p_state: String) -> void:
	if _oneshot or HOLD.has(_state):
		return
	play(p_state)


func _enter_tree() -> void:
	if not _pending.is_empty():
		_flush_pending.call_deferred()  # the model's player enters after this node


func _flush_pending() -> void:
	if _pending.is_empty() or _player == null or not is_instance_valid(_player) \
			or not _player.is_inside_tree():
		return
	var p := _pending
	_pending = []
	_state = ""
	play(str(p[0]), float(p[1]))


## Takes a standing pose at once, for a hero shown while the tree is paused (an opening dialogue
## comes before the first animation frame, which would leave the arms straight out).
func pose_now() -> void:
	_pose_now.call_deferred()  # after _flush_pending's own deferral


func _pose_now() -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	_flush_pending()
	if _state == "":
		play("idle")
	_player.advance(0.05)


func _on_clip_finished(anim_name: StringName) -> void:
	if _player == null or str(anim_name) != clip_for(_state):
		return
	if LOOPING.has(_state):
		_player.play(str(anim_name), 0.0, _speed)
		_player.seek(0.0, true)
		return
	_oneshot = false
	if HOLD.has(_state):
		return
	play("idle")


func _add(mesh: Mesh, color: Color, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.material(color)
	mi.position = at
	_body.add_child(mi)
