class_name StageLayout
extends RefCounted
## A stage's parsed JSON (see data/stages/*.json) plus geometry queries. World y grows
## downward; a ground span is Vector3(x0, x1, top_y).

const KILL_PLANE_Y := 900.0
const RESPAWN_BACKOFF := 40.0
const BOSS_LEAD := 400.0

var id := ""
var world := 1
var stage_name := ""
var difficulty := 1.0
var recommended_power := 0
var item_level := 1
var length := 0.0
var end_x := 0.0
var rewards := {"coins": 0, "xp": 0, "first_clear_crystals": 0}
var ground: Array[Vector3] = []
var platforms: Array[Vector3] = []   # (x, top_y, width)
var checkpoints: Array[float] = []
var villagers: Array[Vector2] = []
var pickups: Array = []
var secrets: Array = []
var spawns: Array = []
var arenas: Array = []
var boss := ""
var reward_room := false
## Where the hero triggers the boss fight (optional "boss_x"; default a few hundred px before end_x).
var boss_x := 0.0
## Multiplies the backdrop colours (a darker, tinted look); white = untouched. Optional "backdrop_tint" hex.
var backdrop_tint := Color.WHITE


static func from_dict(d: Dictionary) -> StageLayout:
	var l := StageLayout.new()
	l.id = str(d.get("id", ""))
	l.world = int(d.get("world", 1))
	l.stage_name = str(d.get("name", ""))
	l.difficulty = float(d.get("difficulty", 1.0))
	l.recommended_power = int(d.get("recommended_power", 0))
	l.item_level = maxi(1, int(d.get("item_level", 1)))
	l.length = float(d.get("length", 0))
	l.end_x = float(d.get("end_x", l.length))
	var rw: Variant = d.get("rewards", {})
	if rw is Dictionary:
		for k in l.rewards:
			l.rewards[k] = int(rw.get(k, 0))
	for g in _arr(d, "ground"):
		if g is Array and g.size() >= 3:
			l.ground.append(Vector3(float(g[0]), float(g[1]), float(g[2])))
	for p in _arr(d, "platforms"):
		if p is Array and p.size() >= 3:
			l.platforms.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	for c in _arr(d, "checkpoints"):
		l.checkpoints.append(float(c))
	for v in _arr(d, "villagers"):
		if v is Array and v.size() >= 2:
			l.villagers.append(Vector2(float(v[0]), float(v[1])))
	l.pickups = _arr(d, "pickups").duplicate(true)
	l.secrets = _arr(d, "secrets").duplicate(true)
	l.spawns = _arr(d, "spawns").duplicate(true)
	l.arenas = _arr(d, "arenas").duplicate(true)
	l.boss = str(d.get("boss", ""))
	l.reward_room = bool(d.get("reward_room", false))
	l.boss_x = float(d.get("boss_x", l.end_x - BOSS_LEAD))
	var tint := str(d.get("backdrop_tint", ""))
	if tint != "" and Color.html_is_valid(tint):
		l.backdrop_tint = Color.html(tint)
	return l


static func _arr(d: Dictionary, key: String) -> Array:
	var v: Variant = d.get(key, [])
	return v if v is Array else []


## Top of the solid ground at x, or INF over a gap.
func ground_top(x: float) -> float:
	for g in ground:
		if x >= g.x and x <= g.y:
			return g.z
	return INF


func villager_count() -> int:
	return villagers.size()


## Where the hero reappears for a checkpoint at checkpoint_x: just above the ground
## there, or, over a gap, 40 px before the end of the nearest span behind it.
func respawn_point(checkpoint_x: float) -> Vector2:
	var top := ground_top(checkpoint_x)
	if top != INF:
		return Vector2(checkpoint_x, top - 1.0)
	var best: Variant = null
	for g in ground:
		if g.y <= checkpoint_x and (best == null or g.y > best.y):
			best = g
	if best == null:
		# Nothing behind it: fall back to the start of the first span ahead.
		for g in ground:
			if best == null or g.x < best.x:
				best = g
		if best == null:
			return Vector2(checkpoint_x, -1.0)
		return Vector2(best.x + RESPAWN_BACKOFF, best.z - 1.0)
	return Vector2(best.y - RESPAWN_BACKOFF, best.z - 1.0)
