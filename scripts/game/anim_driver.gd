class_name AnimDriver
extends RefCounted
## Drives a KayKit AnimationPlayer through an AnimationTree:
##   locomotion (idle <-> run blend) -> upper-body one-shot (attacks while moving)
##   -> full-body one-shot (dodge, big skills, hit, death).
## Built in code so heroes and enemies share it.

const UPPER_BONES := ["chest", "spine", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l",
	"handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r", "elbowIK.l",
	"elbowIK.r", "handIK.l", "handIK.r"]

var player: AnimationPlayer
var tree: AnimationTree
var idle_anim := "Idle"
var run_anim := "Running_A"
var _upper_anim: AnimationNodeAnimation
var _full_anim: AnimationNodeAnimation
var _upper_one: AnimationNodeOneShot
var _full_one: AnimationNodeOneShot
var _dead := false


func _init(p_player: AnimationPlayer, idle := "Idle", run := "Running_A") -> void:
	player = p_player
	idle_anim = idle if player.has_animation(idle) else _first_existing(["Idle", "Unarmed_Idle"])
	run_anim = run if player.has_animation(run) else _first_existing(["Running_A", "Walking_A"])
	Models.loop_animations(player)
	tree = AnimationTree.new()
	var bt := AnimationNodeBlendTree.new()

	var loco := AnimationNodeBlendSpace1D.new()
	var a_idle := AnimationNodeAnimation.new()
	a_idle.animation = idle_anim
	var a_run := AnimationNodeAnimation.new()
	a_run.animation = run_anim
	loco.add_blend_point(a_idle, 0.0, -1, "idle")
	loco.add_blend_point(a_run, 1.0, -1, "run")
	bt.add_node("loco", loco, Vector2(0, 0))

	_upper_anim = AnimationNodeAnimation.new()
	_upper_anim.animation = idle_anim
	bt.add_node("upper_anim", _upper_anim, Vector2(0, 200))
	_upper_one = AnimationNodeOneShot.new()
	_upper_one.fadein_time = 0.08
	_upper_one.fadeout_time = 0.15
	_upper_one.filter_enabled = true
	bt.add_node("upper", _upper_one, Vector2(250, 0))

	_full_anim = AnimationNodeAnimation.new()
	_full_anim.animation = idle_anim
	bt.add_node("full_anim", _full_anim, Vector2(250, 200))
	_full_one = AnimationNodeOneShot.new()
	_full_one.fadein_time = 0.06
	_full_one.fadeout_time = 0.15
	bt.add_node("full", _full_one, Vector2(500, 0))

	bt.connect_node("upper", 0, "loco")
	bt.connect_node("upper", 1, "upper_anim")
	bt.connect_node("full", 0, "upper")
	bt.connect_node("full", 1, "full_anim")
	bt.connect_node("output", 0, "full")
	tree.tree_root = bt
	player.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	_set_upper_filters()
	tree.active = true


func _first_existing(names: Array) -> String:
	for n in names:
		if player.has_animation(n):
			return n
	var all := player.get_animation_list()
	return all[0] if not all.is_empty() else ""


func _set_upper_filters() -> void:
	# Track paths look like "Rig/Skeleton3D:chest"; take them from the idle clip.
	if not player.has_animation(idle_anim):
		return
	var a := player.get_animation(idle_anim)
	for t in a.get_track_count():
		var p := a.track_get_path(t)
		if p.get_subname_count() > 0 and String(p.get_subname(0)) in UPPER_BONES:
			_upper_one.set_filter_path(p, true)


## 0 = standing, 1 = full run.
func set_move(amount: float) -> void:
	if tree != null and not _dead:
		tree.set("parameters/loco/blend_position", clampf(amount, 0.0, 1.0))


func upper(anim: String) -> void:
	if _dead or not player.has_animation(anim):
		return
	_upper_anim.animation = anim
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func full(anim: String) -> void:
	if _dead or not player.has_animation(anim):
		return
	_full_anim.animation = anim
	tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func length(anim: String) -> float:
	return player.get_animation(anim).length if player.has_animation(anim) else 0.0


## Death: stop the tree and hold the death clip's last frame.
func die(anim: String) -> void:
	_dead = true
	tree.active = false
	if player.has_animation(anim):
		player.play(anim)
	elif player.has_animation("Death_A"):
		player.play("Death_A")


## Plays a looping/held clip straight on the player (e.g. a hidden tiyanak's floor pose).
func hold(anim: String) -> void:
	if player.has_animation(anim):
		tree.active = false
		player.play(anim)


func release() -> void:
	if not _dead:
		player.stop()
		tree.active = true
