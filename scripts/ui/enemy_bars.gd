class_name EnemyBars
extends RefCounted
## HP bars over enemies' heads. tick() keeps one Entry per enemy (what is shown and how full);
## draw() paints them on the HUD's canvas. settings.enemy_bars picks who gets one:
##   "always"  everyone in RANGE;
##   "combat"  from noticing the hero or losing hp until QUIET_TIME without either (default);
##   "locked"  only the lock-on target.
## The lock-on target always has a larger bar with its name. The enemy the boss bar follows gets
## none, nor does a hidden wisp or a shadow double (a bar would give it away). Bars hide behind
## walls: at most RAYS_PER_TICK sight checks a tick, each enemy's re-checked every RAY_GAP.

const QUIET_TIME := 4.0
const RANGE := 24.0
## Past here an enemy without a bar isn't even looked at.
const FAR := RANGE + 6.0
const RAY_GAP := 0.15
const RAYS_PER_TICK := 2
const FADE_IN := 0.12
const FADE_OUT := 0.3
## A killed enemy's bar drains and fades over this long.
const DEATH_LINGER := 0.45
const SIZE := Vector2(62, 7)
const LOCKED_SIZE := Vector2(124, 11)
const POISE_H := 4.0
const HP := Color("#e0443a")
const TRAIL := Color("#ffe3b0")
const POISE := Color("#ffb52e")
const BACK := Color("#2a1418")
## The locked bar never climbs above this (the objective and compass sit there).
const LOCKED_TOP := 128.0


## An hp fraction with a pale strip that waits HOLD s after a hit, then drains to the real hp.
class Strip:
	extends RefCounted

	const HOLD := 0.35
	const SPEED := 0.9  ## of a full bar per second
	const FLASH := 0.12

	var frac := 1.0
	var shown := 1.0
	var hold := 0.0
	var flash := 0.0

	func _init(start := 1.0) -> void:
		frac = start
		shown = start

	## True when `value` is a new loss of hp.
	func update(value: float, delta: float) -> bool:
		var f := clampf(value, 0.0, 1.0)
		flash = maxf(0.0, flash - delta)
		var hurt := f < frac - 0.0001
		frac = f
		if hurt:
			hold = HOLD
			flash = FLASH
		elif hold > 0.0:
			hold = maxf(0.0, hold - delta)
		else:
			shown = move_toward(shown, frac, SPEED * delta)
		shown = maxf(shown, frac)
		return hurt


class Entry:
	extends RefCounted

	## Untyped: it may be freed while the entry fades.
	var node: Variant = null
	var trail := Strip.new()
	## Seconds left of "in combat".
	var show_t := 0.0
	var alpha := 0.0
	var locked := false
	var clear_sight := false
	var ray_age := INF
	var dying := 0.0
	## 0..1: how close it is to a stagger; -1 when it has no such line.
	var stagger := -1.0
	var staggered := false
	var at := Vector3.ZERO
	var title := ""


var _entries: Dictionary = {}  # instance id -> Entry


func clear() -> void:
	_entries.clear()


func entry_for(n: Object) -> Entry:
	return _entries.get(n.get_instance_id()) if n != null and is_instance_valid(n) else null


## True while a bar is drawn for `n`.
func is_shown(n: Object) -> bool:
	var e := entry_for(n)
	return e != null and e.alpha > 0.0


## The entries drawn now.
func shown() -> Array[Entry]:
	var out: Array[Entry] = []
	for e: Entry in _entries.values():
		if e.alpha > 0.0:
			out.append(e)
	return out


## One step. `nodes` are the living enemies, `locked` the lock-on target (or null), `boss` the
## node the boss bar follows (or null), `sight` a Callable(node) -> bool: nothing in the way.
func tick(delta: float, nodes: Array, locked: Variant, boss: Variant, hero_pos: Vector3,
		mode: String, sight: Callable) -> void:
	var lock: Variant = locked if is_instance_valid(locked) else null
	var list := nodes.duplicate()
	if lock != null and not list.has(lock):
		list.append(lock)  # a spirit nest is lockable but in no "enemies" group
	var live := {}
	var rays: Array[Entry] = []
	for n: Variant in list:
		if not is_instance_valid(n) or not ("hp" in n) or not _alive(n) or not can_have_bar(n):
			continue
		var id: int = n.get_instance_id()
		var e: Entry = _entries.get(id)
		if (e == null or e.alpha <= 0.0) and n != lock and not is_same(n, boss) and n is Node3D \
				and hero_pos.distance_squared_to((n as Node3D).global_position) > FAR * FAR:
			continue  # no bar to show or fade: not worth reading
		live[id] = true
		if e == null:
			e = Entry.new()
			e.node = n
			_entries[id] = e
		_read(e, delta)
		e.locked = n == lock
		var far: bool = hero_pos.distance_to(e.at) > RANGE
		if engaged(n) and not far:
			e.show_t = QUIET_TIME
		var want: bool = not is_same(n, boss) and (e.locked or (not far and _wanted(e, mode)))
		if not want or _is_hidden(n):
			e.clear_sight = false
			e.ray_age = INF
		else:
			e.ray_age += delta
			if e.ray_age >= RAY_GAP:
				rays.append(e)
		if is_same(n, boss) or _is_hidden(n):
			e.alpha = 0.0  # at once: a fading bar would still point at it
		else:
			_fade(e, want and e.clear_sight, delta)
	_look(rays, sight)
	for id in _entries.keys():
		if not live.has(id):
			_let_go(id, delta)


## The longest-waiting entries get this tick's sight checks.
func _look(rays: Array[Entry], sight: Callable) -> void:
	rays.sort_custom(func(a: Entry, b: Entry) -> bool:
		if a.locked != b.locked and minf(a.ray_age, b.ray_age) < 1.0:
			return a.locked
		return a.ray_age > b.ray_age)
	for i in mini(RAYS_PER_TICK, rays.size()):
		rays[i].clear_sight = bool(sight.call(rays[i].node))
		rays[i].ray_age = 0.0


## A dead enemy's bar drains and fades; anything else that left goes at once.
func _let_go(id: int, delta: float) -> void:
	var e: Entry = _entries[id]
	var fell: bool = is_instance_valid(e.node) and "hp" in e.node and int(e.node.hp) <= 0
	if not fell or e.alpha <= 0.0 or not can_have_bar(e.node):
		_entries.erase(id)
		return
	e.dying += delta
	e.stagger = -1.0
	e.trail.update(0.0, delta)
	e.trail.hold = 0.0
	e.alpha = clampf(1.0 - e.dying / DEATH_LINGER, 0.0, 1.0)
	if e.dying >= DEATH_LINGER:
		_entries.erase(id)


func _read(e: Entry, delta: float) -> void:
	var n: Variant = e.node
	if e.trail.update(hp_frac(n), delta):
		e.show_t = QUIET_TIME
	else:
		e.show_t = maxf(0.0, e.show_t - delta)
	e.at = bar_point(n) + draw_offset(n)
	var max_poise := int(n.max_poise) if "max_poise" in n else 0
	e.staggered = n.has_method("state") and str(n.call("state")) == "stagger"
	if max_poise <= 1:
		e.stagger = -1.0  # any hit staggers it: no line to fill
	else:
		# Poise resets to full when it breaks, so the line stays full while it staggers.
		e.stagger = 1.0 if e.staggered else clampf(1.0 - float(n.poise) / float(max_poise), 0.0, 1.0)
	if e.title == "":
		e.title = title_for(n)


func _wanted(e: Entry, mode: String) -> bool:
	match mode:
		"always":
			return true
		"locked":
			return false
	return e.show_t > 0.0


func _fade(e: Entry, on: bool, delta: float) -> void:
	e.alpha = move_toward(e.alpha, 1.0 if on else 0.0, delta / (FADE_IN if on else FADE_OUT))


# --- reading an enemy -------------------------------------------------------------------------

static func hp_frac(n: Object) -> float:
	var top := 1
	if "max_hp" in n:
		top = maxi(1, int(n.get("max_hp")))
	return clampf(float(n.get("hp")) / float(top), 0.0, 1.0)


## It has noticed the hero (its brain has left "idle").
static func engaged(n: Object) -> bool:
	return n.has_method("state") and not ["idle", "dead", ""].has(str(n.call("state")))


## Shadow doubles look exactly like the Aswang; a bar would tell them apart.
static func can_have_bar(n: Object) -> bool:
	return not n is ShadowDouble and not (n is DecoySpirit and (n as DecoySpirit).is_copy())


static func _is_hidden(n: Object) -> bool:
	return n.has_method("is_hidden") and bool(n.call("is_hidden"))


static func _alive(n: Object) -> bool:
	return not n.has_method("is_alive") or bool(n.call("is_alive"))


## Where the bar sits in the world: just over the head.
static func bar_point(n: Object) -> Vector3:
	if n.has_method("bar_point"):
		return n.call("bar_point")
	if n.has_method("lock_point"):
		return (n.call("lock_point") as Vector3) + Vector3.UP * 0.9
	return (n as Node3D).global_position + Vector3.UP


## How far the drawn enemy is from its physics position (it is drawn in between ticks).
static func draw_offset(n: Object) -> Vector3:
	var at := n as Node3D
	if at == null or not at.is_inside_tree():
		return Vector3.ZERO
	return at.get_global_transform_interpolated().origin - at.global_position


static func title_for(n: Object) -> String:
	var kind := str(n.get("kind")) if "kind" in n else ""
	return str(Db.enemy(kind).get("name", kind.capitalize())) if kind != "" else ""


# --- drawing ----------------------------------------------------------------------------------

func draw(canvas: Control, camera: Camera3D, font: Font) -> void:
	if camera == null:
		return
	var list := shown()
	list.sort_custom(func(a: Entry, b: Entry) -> bool:  # far first, the locked one on top
		if a.locked != b.locked:
			return b.locked
		return camera.global_position.distance_squared_to(a.at) > camera.global_position.distance_squared_to(b.at))
	for e in list:
		if camera.is_position_behind(e.at):
			continue
		var p := camera.unproject_position(e.at)
		if p.x < 0.0 or p.x > canvas.size.x or p.y < -80.0 or p.y > canvas.size.y:
			continue
		var near := clampf(inverse_lerp(20.0, 6.0, camera.global_position.distance_to(e.at)), 0.0, 1.0)
		if e.locked:
			p.y = maxf(p.y, LOCKED_TOP)
			draw_bar(canvas, Rect2(p - Vector2(LOCKED_SIZE.x * 0.5, LOCKED_SIZE.y), LOCKED_SIZE), e, 3.0)
			var name_at := p + Vector2(-150.0, -LOCKED_SIZE.y - 9.0)
			canvas.draw_string_outline(font, name_at, e.title, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 19, 7,
					Color(UiKit.INK, e.alpha))
			canvas.draw_string(font, name_at, e.title, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 19,
					Color(UiKit.TEXT, e.alpha))
		else:
			var s := SIZE * lerpf(0.7, 1.0, near)
			draw_bar(canvas, Rect2(p - Vector2(s.x * 0.5, s.y), s), e, 2.0)


static func draw_bar(canvas: Control, r: Rect2, e: Entry, ink: float) -> void:
	var a := e.alpha
	draw_hp(canvas, r, e.trail, ink, HP, a)
	if e.stagger > 0.0:
		var line := Rect2(r.position + Vector2(0.0, r.size.y + ink), Vector2(r.size.x, POISE_H))
		canvas.draw_rect(line.grow(ink), Color(UiKit.INK, a))
		var col := POISE
		if e.staggered:
			col = POISE.lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03))
		canvas.draw_rect(Rect2(line.position, Vector2(line.size.x * e.stagger, line.size.y)), Color(col, a))


## The shared hp strip (the boss bar uses it too): ink edge, dark back, pale trail, hp, and a
## white flash for a moment after a hit.
static func draw_hp(canvas: Control, r: Rect2, t: Strip, ink: float, col: Color, alpha := 1.0) -> void:
	canvas.draw_rect(r.grow(ink), Color(UiKit.INK, alpha))
	canvas.draw_rect(r, Color(BACK, alpha))
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * t.shown, r.size.y)), Color(TRAIL, alpha))
	var fill := Rect2(r.position, Vector2(r.size.x * t.frac, r.size.y))
	canvas.draw_rect(fill, Color(Color.WHITE if t.flash > 0.0 else col, alpha))
	if t.flash <= 0.0:
		canvas.draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.35)),
				Color(col.lightened(0.3), alpha))
