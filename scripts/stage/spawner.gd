class_name Spawner
extends Node
## Runs a stage's enemies. Trigger spawns (layout.spawns) fire once when the camera's
## right edge passes `at`; lock arenas (layout.arenas) pin the camera when the hero passes
## from + ARENA_TRIGGER, run their waves in order (next wave when the current one is
## dead), then unlock. Enemies appear just off the visible edge (CameraMath.spawn_x),
## drop from the canopy ("top") or rise from the ground ("ground"). At most MAX_ALIVE
## live at once; extras wait in a SpawnQueue. Own _physics_process drives everything.
##
## Stage hooks: setup(...), signals arena_started / arena_cleared / dropped, alive_count(),
## clear_all(), restart_current_wave().

signal arena_started(index: int)
signal arena_cleared(index: int)
## Re-emitted from every enemy; Stage turns "coin" into a Pickup.
signal dropped(kind: String, at: Vector2)
signal enemy_died(enemy: Enemy)

const MAX_ALIVE := 20
const ARENA_TRIGGER := 200.0
const WAVE_GAP := 0.8
const TRIGGER_INTERVAL := 0.4
const WAVE_INTERVAL := 0.35
const EDGE_PAD := 60.0
const REF_GROUND := 600.0

var layout: StageLayout
var camera: ForwardCamera
var hero: Node2D
var spawn_root: Node2D

var _fired: Array[bool] = []
var _arena_done: Array[bool] = []
var _arena := -1
var _wave := -1
var _wave_gap := 0.0
var _queue := SpawnQueue.new()
var _wave_queue := SpawnQueue.new()
var _alive: Array = []
var _rng := RandomNumberGenerator.new()


func setup(p_layout: StageLayout, p_camera: ForwardCamera, p_hero: Node2D, p_spawn_root: Node2D) -> void:
	layout = p_layout
	camera = p_camera
	hero = p_hero
	spawn_root = p_spawn_root
	_rng.randomize()
	_fired.resize(layout.spawns.size())
	_fired.fill(false)
	_arena_done.resize(layout.arenas.size())
	_arena_done.fill(false)


func alive_count() -> int:
	_prune()
	return _alive.size()


func arena_index() -> int:
	return _arena


## Removes every enemy and pending spawn without kills or drops (boss death, game over).
## An active arena then finishes on the next tick (camera unlocks, arena_cleared fires).
## `keep` is spared (the dying boss, which plays its die animation and frees itself).
func clear_all(keep: Node = null) -> void:
	_queue.clear()
	_wave_queue.clear()
	for e in _alive:
		if is_instance_valid(e) and e != keep:
			e.remove_silently()
	_alive.clear()
	if _arena >= 0:
		_wave = _arena_waves(_arena).size()
		_wave_gap = 0.0


## Dying inside an arena: drop the current wave's enemies and start that wave over.
func restart_current_wave() -> void:
	if _arena < 0 or _wave < 0 or _wave >= _arena_waves(_arena).size():
		return
	_wave_queue.clear()
	for e in _alive:
		if is_instance_valid(e) and e.has_meta("wave_arena"):
			e.remove_silently()
	_prune()
	_begin_wave(_wave)


## Respawn outside the locked arena: unlock the camera, drop the arena's enemies and mark the
## arena as not started so it triggers again when the hero reaches it.
func abort_arena() -> void:
	if _arena < 0:
		return
	_wave_queue.clear()
	for e in _alive:
		if is_instance_valid(e) and e.has_meta("wave_arena"):
			e.remove_silently()
	_prune()
	_arena = -1
	_wave = -1
	_wave_gap = 0.0
	camera.unlock()


func _physics_process(delta: float) -> void:
	if layout == null or camera == null or hero == null:
		return
	var vw := camera.view_w()
	var right := camera.left + vw
	for i in Spawner.due_triggers(layout.spawns, _fired, right):
		_fired[i] = true
		_queue.push_all(SpawnQueue.expand([layout.spawns[i]], TRIGGER_INTERVAL))
	if _arena < 0:
		var next := Spawner.arena_to_start(layout.arenas, _arena_done, hero.global_position.x)
		if next >= 0:
			_start_arena(next)
	else:
		_tick_arena(delta)
	_prune()
	for it in _wave_queue.step(delta, _alive.size(), MAX_ALIVE):
		_spawn_item(it, true)
	for it in _queue.step(delta, _alive.size(), MAX_ALIVE):
		_spawn_item(it, false)


func _start_arena(i: int) -> void:
	_arena = i
	var a: Dictionary = layout.arenas[i]
	camera.lock_arena(float(a.get("from", 0.0)), float(a.get("to", 0.0)))
	arena_started.emit(i)
	_wave = -1
	_wave_gap = 0.0


func _tick_arena(delta: float) -> void:
	var waves := _arena_waves(_arena)
	if _wave >= 0 and _wave < waves.size() and not _wave_over():
		return
	if _wave_gap > 0.0:
		_wave_gap -= delta
		return
	if _wave + 1 < waves.size():
		_begin_wave(_wave + 1)
		_wave_gap = WAVE_GAP
		return
	var done := _arena
	_arena_done[done] = true
	_arena = -1
	_wave = -1
	camera.unlock()
	arena_cleared.emit(done)


func _arena_waves(i: int) -> Array:
	var w: Variant = layout.arenas[i].get("waves", [])
	return w if w is Array else []


func _begin_wave(w: int) -> void:
	_wave = w
	var entries: Variant = _arena_waves(_arena)[w]
	if entries is Dictionary:
		entries = [entries]
	if entries is Array:
		_wave_queue.push_all(SpawnQueue.expand(entries, WAVE_INTERVAL))


func _wave_over() -> bool:
	if not _wave_queue.is_empty():
		return false
	for e in _alive:
		if is_instance_valid(e) and not e.dead and e.has_meta("wave_arena"):
			return false
	return true


func _prune() -> void:
	var live: Array = []
	for e in _alive:
		if is_instance_valid(e) and not e.dead:
			live.append(e)
	_alive = live


func _spawn_item(it: Dictionary, in_wave: bool) -> void:
	var id := str(it.get("enemy", ""))
	if Db.enemy(id).is_empty():
		push_warning("Spawner: unknown enemy '%s'" % id)
		return
	var flying := bool(Db.enemy(id).get("flying", false))
	var p := Spawner.spawn_point(layout, flying, str(it.get("from", "right")),
			camera.left, camera.view_w(), _rng)
	if p.is_empty():
		return
	var e := _make(id, p.pos)
	if in_wave:
		e.set_meta("wave_arena", _arena)
	if p.rise:
		e.rise()


## Public: spawns an enemy by id outside the trigger/wave queues (boss fights).
func spawn_enemy(id: String, pos: Vector2) -> Enemy:
	return _make(id, pos)


## Makes one enemy at a world position and registers it. Also the matriarch's summon hook.
func _make(id: String, pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(id, layout.difficulty)
	e.hero = hero
	e.layout = layout
	e.camera = camera
	e.summoner = _summon
	e.position = pos
	spawn_root.add_child(e)
	e.dropped.connect(func(kind: String, at: Vector2): dropped.emit(kind, at))
	e.died.connect(func(en: Enemy): enemy_died.emit(en))
	_alive.append(e)
	return e


func _summon(id: String, at: Vector2, source: Enemy) -> Enemy:
	if layout == null or Db.enemy(id).is_empty():
		return null
	var e := _make(id, at)
	if source != null and source.has_meta("wave_arena"):
		e.set_meta("wave_arena", source.get_meta("wave_arena"))
	return e


# --- pure helpers (see tests/unit/test_spawner.gd) -------------------------

## Indices of not-yet-fired spawns whose trigger x the camera's right edge has reached.
static func due_triggers(spawns: Array, fired: Array, cam_right: float) -> Array[int]:
	var out: Array[int] = []
	for i in spawns.size():
		if i < fired.size() and fired[i]:
			continue
		if spawns[i] is Dictionary and cam_right >= float(spawns[i].get("at", INF)):
			out.append(i)
	return out


## First unfinished arena whose trigger (from + ARENA_TRIGGER) the hero has passed, or -1.
static func arena_to_start(arenas: Array, done: Array, hero_x: float) -> int:
	for i in arenas.size():
		if i < done.size() and done[i]:
			continue
		if arenas[i] is Dictionary and hero_x >= float(arenas[i].get("from", INF)) + ARENA_TRIGGER:
			return i
	return -1


## Where an enemy appears. from: "left"/"right" (just off the view edge), "top" (drops
## from y -60 at a random x in view) or "ground" (rises at a random x in view).
## Returns {pos: Vector2, rise: bool}, or {} when no ground can be found for a walker.
static func spawn_point(lay: StageLayout, flying: bool, from: String, left: float,
		view_w: float, rng: RandomNumberGenerator) -> Dictionary:
	match from:
		"top":
			var tx := _pick_x(lay, flying, left, view_w, rng)
			if tx == INF:
				return {}
			return {"pos": Vector2(tx, -60.0), "rise": false}
		"ground":
			var gx := _pick_x(lay, false, left, view_w, rng)
			if gx == INF:
				return {}
			return {"pos": Vector2(gx, lay.ground_top(gx) - 1.0), "rise": true}
	var side := "left" if from == "left" else "right"
	var sx := CameraMath.spawn_x(side, left, view_w)
	if flying:
		var ref := _ref_ground(lay, sx)
		return {"pos": Vector2(sx, ref - rng.randf_range(120.0, 340.0)), "rise": false}
	var top := lay.ground_top(sx)
	if top != INF:
		return {"pos": Vector2(sx, top - 1.0), "rise": false}
	# Over a gap: walk inward until there is ground; if that is already on screen, rise there.
	var step := 60.0 if side == "left" else -60.0
	var x := sx
	for i in 12:
		x += step
		var t := lay.ground_top(x)
		if t != INF:
			var visible := x >= left and x <= left + view_w
			return {"pos": Vector2(x, t - 1.0), "rise": visible}
	return {}


static func _ref_ground(lay: StageLayout, x: float) -> float:
	var t := lay.ground_top(x)
	return REF_GROUND if t == INF else t


## Random x inside the view (with padding); walkers need ground there. INF if none.
static func _pick_x(lay: StageLayout, flying: bool, left: float, view_w: float,
		rng: RandomNumberGenerator) -> float:
	for i in 8:
		var x := rng.randf_range(left + EDGE_PAD, left + view_w - EDGE_PAD)
		if flying or lay.ground_top(x) != INF:
			return x
	return INF
