class_name SmokeBank
extends FogBank
## Smoke over some cells (marker `smoke`: `cells`, `near`). It hides what is inside. Teks's reveal
## or gust, or the Spirit Lantern, blows it off for CLEAR_TIME; anyone else feels their way.

const CLEAR_TIME := 12.0
const REACH := 6.0

var _all: Dictionary = {}
var _clear_t := 0.0
var _puffs: MultiMeshInstance3D = null
var _shown := 1.0
var _kit: Node = null


func setup(l: LevelLayout, m: Dictionary) -> void:
	super.setup(l, m)
	near = float(m.get("near", 11.0))
	add_to_group("smoke")
	add_to_group("hidden")  # the Spirit Lantern's reveal reaches it
	_all = _cells
	var here := LayoutValidator.cell_of(m)
	var origin := l.world_pos(here.x, here.y, float(LevelBuilder.floor_height(l.cell_at(here.x, here.y))))
	var pts := PackedVector3Array()
	var i := 0
	for c: Vector2i in _all:
		if (c.x * 3 + c.y * 5) % 7 < 3 and pts.size() < 90:
			pts.append(l.world_pos(c.x, c.y, float(LevelBuilder.floor_height(l.cell_at(c.x, c.y)))) - origin + Vector3(0, 0.7 + 0.45 * float(i % 3), 0))
			i += 1
	_puffs = WoodLook.puffs(pts, 4.2, Color(0.5, 0.45, 0.42, 0.3))
	add_child(_puffs)


func is_clear() -> bool:
	return _clear_t > 0.0


func reveal(seconds: float) -> void:
	clear(minf(seconds, CLEAR_TIME))


func clear(seconds: float) -> void:
	if _clear_t <= 0.0:
		Audio.sfx_at("gust_blow", global_position, 1.1)
	_clear_t = maxf(_clear_t, seconds)
	_cells = {}


## Whether `p` is in the smoke or within REACH of it.
func close_to(p: Vector3) -> bool:
	for c: Vector2i in _all:
		if Vector2((float(c.x) + 0.5) * _size - p.x, (float(c.y) + 0.5) * _size - p.z).length() < REACH:
			return true
	return false


func _on_spell(spell: String) -> void:
	var hero := Hero.current(get_tree())
	if (spell == "reveal" or spell == "gust") and hero != null and close_to(hero.global_position):
		clear(CLEAR_TIME)


func _process(delta: float) -> void:
	super._process(delta)
	var hero := Hero.current(get_tree())
	if hero != null and hero.kit != _kit:
		_kit = hero.kit
		if _kit != null and _kit.has_signal("spell_cast"):
			_kit.connect("spell_cast", _on_spell)
	if _clear_t > 0.0:
		_clear_t -= delta
		if _clear_t <= 0.0:
			_cells = _all
	var want := 0.0 if is_clear() else 1.0
	if _shown != want:
		_shown = move_toward(_shown, want, delta / 1.2)
		WoodLook.show(_puffs, _shown)
