extends Node
## Times every frame of a run and tells the slowest apart: what was added to the scene, what left it.
## The fight bot carries one with --hitches (tools/hitches.sh).

const KEEP := 6

var _last := 0
var _in := {}
var _out := {}
var _all: Array[float] = []
var _worst: Array = []
var _physics := 0
var _was := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(n: Node) -> void: _count(_in, n))
	get_tree().node_removed.connect(func(n: Node) -> void: _count(_out, n))
	get_tree().process_frame.connect(_tick)
	get_tree().physics_frame.connect(func() -> void: _physics = Time.get_ticks_usec())
	# A player's sounds are read while the title screen is up, which a run without output skips.
	var audio := get_node("/root/Audio")
	if audio.has_method("to_read"):
		for path in audio.to_read():
			audio._stream(path)
	_last = Time.get_ticks_usec()


func _count(into: Dictionary, n: Node) -> void:
	var s := n.get_script() as Script
	var what := str(s.resource_path.get_file().get_basename()) if s != null else n.get_class()
	into[what] = int(into.get(what, 0)) + 1


func _tick() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_all.append(ms)
	if _worst.size() < KEEP or ms > _worst[-1][0]:
		_worst.append([ms, _all.size() / 60.0, _in.duplicate(), _out.duplicate(), _about((now - _physics) / 1000.0)])
		_worst.sort_custom(func(a, b): return a[0] > b[0])
		_worst.resize(mini(KEEP, _worst.size()))
	_in.clear()
	_out.clear()
	_last = Time.get_ticks_usec()


## The physics share of the frame, the hero (a jump is the bot setting them down elsewhere), who is awake.
func _about(physics: float) -> String:
	var lvl := get_tree().get_first_node_in_group("level")
	if lvl == null or lvl.hero == null:
		return ""
	var at: Vector3 = lvl.hero.global_position
	var states := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		states[str(e.state())] = int(states.get(str(e.state()), 0)) + 1
	var out := "physics %.1f, hero moved %.1f m, %s" % [physics, at.distance_to(_was), states]
	return out


func _physics_process(_delta: float) -> void:
	var lvl := get_tree().get_first_node_in_group("level")
	if lvl != null and lvl.hero != null:
		_was = lvl.hero.global_position


func tell(what: String) -> void:
	var t := _all.duplicate()
	t.sort()
	print("HITCH %s: usual %.2f  slow %.2f  over 4 ms: %d of %d" % [what, t[t.size() / 2], t[int(t.size() * 0.98)],
			t.filter(func(x): return x > 4.0).size(), t.size()])
	for w in _worst:
		print("  hitch %.1f ms at %.1f s  %s  in %s  out %s" % [w[0], w[1], w[4], str(w[2]).left(230), str(w[3]).left(90)])
