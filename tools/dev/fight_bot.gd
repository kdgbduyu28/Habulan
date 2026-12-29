extends SceneTree
## Fights a boss with the buttons a player has, to find fights that can't be won, drag on, or hit
## someone who does the right thing. It sees a warning after REACT seconds, learns how long each one
## lasts, backs off from swings,
## leaves lanes and marked circles, rolls through rings, stands in a wave's gap, and attacks the
## rest of the time. It has the recommended level, no upgrades, charms or potions, and knows none of
## the heroes' special answers but Teks's ward, so a careful person should do better.
##   tools/fight.sh                 every boss with every hero, or: tools/fight.sh 3-B:nene
##   FIGHT_ARGS=--camp tools/fight.sh 3-B:nene   only stands in the way in and shoots (must not win)
##   tools/fight.sh --levels        every ordinary enemy of the other 30 levels, one after the other
## Prints a line per try: won or lost, seconds, hits taken and what landed them.

## Seconds before a warning registers; each try is a little quicker or slower (`late`).
const REACT := 0.27
const TRIES := 3
const STEP := 1.0 / 60.0
## Where the floor turns bad without going away: how far from the middle to stay.
const LIMIT := {"2-B": 6.6, "5-B": 6.4, "6-B": 14.0}
const LONGEST := 240.0
const REACH := {"totoy": 1.7, "nene": 7.0, "teks": 2.9}

var lvl = null
var boss = null
var pad = null
var hurts := {}
var taken := 0
var falls := 0
var ground_doing := 0
var ground_speed := 0.0
var was_at := Vector3.ZERO  # the last ground under the hero
var home := Vector3.ZERO
var late := 0.0
var casts := 0
var phased := false
var mark := 0.0
var mark_hp := 0
var side := 1.0
var dodge := false
var soon := 9.0
var was_doing := 0
var last_tell := 0.0
var trail := ""
var known := {}
## --levels: all of a level's enemies, nearest first, with what each kind cost.
var brawl := false
var by_kind := {}
var fell_to := {}
var stuck := {}
var beaten := 0


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	await process_frame
	var game := root.get_node("Game")
	var Db = load("res://scripts/core/db.gd")
	for w in Db.load_json("res://data/worlds.json").values():
		for e in (w.levels if w is Dictionary and w.has("levels") else []):
			if e.id == game.level_id:
				game.save.profile.level = int(e.recommended)
	if OS.get_cmdline_user_args().has("--skills"):  # every skill learned, to try the new moves
		for b in Db.skills()[game.selected_hero]:
			for sk in b.skills:
				game.save.skills.get_or_add(game.selected_hero, {})[sk.id] = true
	for id in Db.dialogue():
		game.save.seen[id] = true
	if OS.get_cmdline_user_args().has("--nights"):
		await _nights(game)
		quit()
		return
	_open(game)
	brawl = OS.get_cmdline_user_args().has("--brawl")
	for i in 10:
		await physics_frame
	var hitches = null
	if OS.get_cmdline_user_args().has("--hitches"):
		hitches = load("res://tools/dev/hitch_log.gd").new()
		root.add_child(hitches)
		create_timer(70.0).timeout.connect(func():
			hitches.tell(game.level_id + " " + game.selected_hero)
			quit())
	for n in 1 if OS.get_cmdline_user_args().has("--once") or brawl else TRIES:
		if await _fight(n + 1):
			break
	if hitches != null:
		hitches.tell(game.level_id + " " + game.selected_hero)
	quit()



func _on_hurt(quarters: int) -> void:
	taken += 1
	if brawl:
		var by_whom = lvl.hero.hurt_by.attacker if lvl.hero.hurt_by != null else null
		var k: String = _kind(by_whom) if by_whom != null and is_instance_valid(by_whom) else "the level"
		by_kind[k] = int(by_kind.get(k, 0)) + quarters
	var what := str(boss.state()) if boss != null and is_instance_valid(boss) else "?"
	hurts[what] = int(hurts.get(what, 0)) + 1
	if OS.get_cmdline_user_args().has("--trace"):
		var hero = lvl.hero
		var by = hero.hurt_by
		var who: String = "?" if by == null else "%s of %s" % [by.source, by.attacker.get_script().get_global_name() if by.attacker != null and is_instance_valid(by.attacker) else "?"]
		if by != null and by.attacker != null and is_instance_valid(by.attacker) and "_state_time" in by.attacker:
			var a = by.attacker
			who = "%s (%s %.2f s, %.1f m, %s, %s swing)" % [_kind(a), a.state(), a._state_time, _flat(hero.global_position - a.global_position).length(),
					"his target" if a == boss else "a helper", "second" if a._fast_windup else "first"]
		print("   hit by ", who, ": %d q, %s at %.2f s, %.1f m from him, hero %s, tell %.2f, %d stamina, %s" % [quarters, what, boss._state_time if boss != null and is_instance_valid(boss) else 0.0,
				_flat(hero.global_position - boss.global_position).length() if boss != null and is_instance_valid(boss) else 0.0, load("res://scripts/level/hero.gd").State.keys()[was_doing], last_tell, hero.vitals.stamina, ("" if hero.vitals.focus == null else "focus %d %s, " % [hero.vitals.focus.value, hero.kit.current_spell()]) + trail])


## Opens Game's level with the bot's hands on it.
func _open(game) -> void:
	lvl = load("res://scenes/level.tscn").instantiate()
	root.add_child(lvl)
	if lvl.layout == null or lvl.layout.id != game.level_id:
		lvl.load_level(game.level_id, game.selected_hero)
	pad = load("res://tools/dev/bot_pad.gd").new()
	lvl.touch.queue_free()
	lvl.touch = pad
	pad.visible = false
	lvl.add_child(pad)
	lvl.hero.hurt.connect(_on_hurt)


## The six nights from the first boss on, each shrine used. With --geared, every upgrade and charm slot too.
func _nights(game) -> void:
	var args := OS.get_cmdline_user_args()
	var who := "geared" if args.has("--geared") else ("skilled" if args.has("--skills") else "plain")
	game.save.profile.level = 26
	if args.has("--geared"):
		var Db = load("res://scripts/core/db.gd")
		for u in Db.upgrades():
			game.save.upgrades[str(u.id)] = true
		for c in ["true_name_charm", "ember_charm"]:
			load("res://scripts/core/charms.gd").give(game.save, c)
			load("res://scripts/core/charms.gd").equip(game.save, game.selected_hero, c)
	var run = load("res://scripts/core/six_nights.gd").make(game.selected_hero, args.has("--long"))
	game.nights = run
	var told := PackedStringArray()
	while not run.is_won():
		var id: String = run.level_id()
		game.level_id = id
		_open(game)
		for i in 10:
			await physics_frame
		for cp in lvl.find_children("*", "Area3D", true, false):
			if cp.has_method("activate") and "marker_id" in cp:
				lvl._on_checkpoint(lvl.hero, cp)
		var had: int = lvl.hero.vitals.quarters
		var most: int = lvl.hero.vitals.max_quarters
		var won: bool = await _fight(1)
		for i in 90:  # the kill is told a moment after the last blow
			if not won or run.night > told.size():
				break
			await physics_frame
		told.append("%s %d>%d/%d" % [id, had, lvl.hero.vitals.quarters if won else 0, most])
		if won and run.night < told.size():  # the blow landed but the run was not told
			told.append("NOT COUNTED")
			won = false
		boss = null
		lvl.queue_free()
		for i in 5:
			await process_frame
		if not won:
			break
	print("NIGHTS %s %s%s: %d of 6, %d s   | %s" % [run.hero_id, who, " long" if run.long else "", run.night, int(run.time), ", ".join(told)])


## The boss, or an ordinary level's toughest enemy (its guardian first).
func _find_boss():
	var best = null
	if brawl:
		for e in get_nodes_in_group("enemies"):
			if e.is_alive() and not e.is_queued_for_deletion() and (best == null or \
					e.global_position.distance_to(lvl.hero.global_position) < best.global_position.distance_to(lvl.hero.global_position)):
				best = e
		return best
	for e in lvl._elites if not lvl.layout.id.ends_with("B") and not lvl._elites.is_empty() else get_nodes_in_group("enemies"):
		if best == null or e.max_hp > best.max_hp:
			best = e
	return best


func _fight(n: int) -> bool:
	hurts = {}
	taken = 0
	falls = 0
	casts = 0
	boss = null
	mark = 0.0
	var t := 0.0
	var tell := 0.0
	var was := ""
	var next_hit := 0.0
	var next_dodge := 0.0
	var next_throw := 0.0
	var hero = lvl.hero
	var deaths: int = lvl.result.deaths
	var tells: PackedStringArray = load("res://scripts/ui/windup_arrows.gd").TELLS
	var more = load("res://scripts/worlds/world_packs.gd").list("tells")
	var limit: float = LIMIT.get(lvl.layout.id, 40.0)
	var hearts: int = hero.vitals.quarters
	var hits := 0
	var states := {}
	side = 1.0 if randf() < 0.5 else -1.0
	home = Vector3.ZERO
	# Nothing is random in some fights: without this, ten runs would be the same run ten times.
	for i in randi_range(0, 50):
		await physics_frame
	late = randf_range(-0.05, 0.07)
	while t < (LONGEST if lvl.layout.id.ends_with("B") else (600.0 if brawl else 90.0)):
		await physics_frame
		t += STEP
		paused = false
		if lvl.dialogue_box != null and is_instance_valid(lvl.dialogue_box):
			lvl.dialogue_box.skip()
		if hero.vitals.quarters < hearts and taken == hits:
			falls += 1
			if brawl:
				by_kind["falling"] = int(by_kind.get("falling", 0)) + hearts - hero.vitals.quarters
			if OS.get_cmdline_user_args().has("--trace"):
				print("   fell from ", was_at.snapped(Vector3.ONE * 0.5), " while ", load("res://scripts/level/hero.gd").State.keys()[ground_doing], " at %.1f m/s" % ground_speed)
		if hero.is_on_floor():
			was_at = hero.global_position
			ground_doing = hero.state
			ground_speed = _flat(hero.velocity).length()
		hearts = hero.vitals.quarters
		hits = taken
		if brawl and boss != null and is_instance_valid(boss) and (not boss.is_alive() or t - mark > 25.0):
			if boss.is_alive():  # nothing it does gets through
				stuck[_kind(boss)] = int(stuck.get(_kind(boss), 0)) + 1
				boss.queue_free()
			else:
				beaten += 1
			boss = null
			continue
		if boss == null or not is_instance_valid(boss):
			if not brawl and t > 5.0 and home != Vector3.ZERO:
				return _say(n, "WON", t, states)
			boss = _find_boss()
			if boss == null:
				if brawl:
					return _say_brawl("all beaten", t)
				continue
			mark = t
			mark_hp = boss.hp
			phased = "phase" in boss
			home = boss.home if "home" in boss else boss.global_position
			var from := _flat(hero.global_position - home)
			if not phased:
				_meet(hero)
				continue
			if n > 1:
				continue
			hero.global_position = home + from.normalized() * minf(from.length(), minf(limit, 8.0)) + Vector3.UP * 0.2
			hero.last_safe = hero.global_position
			hero.velocity = Vector3.ZERO
		if brawl and not lvl.cleared and not boss.is_alive():
			continue  # counted at the top of the loop
		if not boss.is_alive() or lvl.cleared:
			return _say_brawl("cleared", t) if brawl else _say(n, "WON", t, states)
		if lvl.result.deaths > deaths:
			var left := int(100.0 * boss.hp / boss.max_hp)
			if not brawl:
				_say(n, "lost, %d%% left" % left, t, states)
			for i in 290:
				paused = false
				await physics_frame
			if brawl:
				deaths = lvl.result.deaths
				hearts = hero.vitals.quarters
				hits = taken
				if boss != null and is_instance_valid(boss):
					var k := _kind(boss)
					fell_to[k] = int(fell_to.get(k, 0)) + 1
					if fell_to[k] >= 3:
						boss.queue_free()
				boss = null
				continue
			return false
		var st := str(boss.state())
		states[st] = float(states.get(st, 0.0)) + STEP
		var warned: bool = tells.has(st) or more.has(st)
		var strike := st != was and tell > 0.0 and not warned
		if st != was and tell > 0.0:
			known[was + _phase()] = tell  # it learns how long each warning lasts, phase by phase
		if st != was and warned:
			side = -side
			tell = 0.0
		was = st
		was_doing = hero.state
		last_tell = tell if warned else last_tell
		trail = ("%s %.1f/%d" % [st.left(9), _flat(hero.global_position - boss.global_position).length(), hero.state] + " < " + trail).left(150) if int(t * 60.0) % 9 == 0 else trail
		tell = tell + STEP if warned else 0.0
		var goal: Node3D = _target(hero)
		var to := _flat(goal.global_position - hero.global_position)
		var dist := to.length()
		var way := to.normalized() if dist > 0.01 else Vector3.FORWARD
		lvl.follow_cam.yaw = atan2(-way.x, -way.z)
		if goal == boss and lvl.lock_on.target == null and int(t * 60.0) % 30 == 0:
			lvl.lock_on.toggle()
		elif goal != boss and lvl.lock_on.target != null:
			lvl.lock_on.release()
		var reach: float = REACH[hero.hero_id] if goal == boss else minf(1.5, REACH[hero.hero_id])
		if boss.hp != mark_hp or (goal != boss and not brawl):
			mark = t
			mark_hp = boss.hp
		if t - mark > 5.0:  # nothing lands from here: close in
			reach = 1.6
		var go := Vector3.ZERO
		if dist > reach + 0.3:
			go = way
		elif dist < reach - 1.5:
			go = -way
		dodge = false
		soon = float(known.get(st + _phase(), (1.2 if st == "wind_slam" else 0.95) - 0.1 * int(_phase()) if phased else float(boss._def.get("windup", 0.8)))) - tell if warned else 9.0
		if st == "windup" and "_fast_windup" in boss:
			soon = _windup(boss) - boss._state_time
		var flee := _danger(hero, st, tell, strike)
		if flee != Vector3.ZERO:
			go = flee
		if OS.get_cmdline_user_args().has("--camp"):  # only stands in the way in and shoots: that must not work
			var spot := _flat(Vector3(25.0, 0.0, 35.6) - hero.global_position)
			flee = Vector3.ZERO
			dodge = false
			go = spot.normalized() if spot.length() > 0.4 else Vector3.ZERO
			soon = 9.0
			reach = 30.0
		var out := _flat(hero.global_position - home)
		if out.length() > (limit - 3.0 if dodge else limit) and go.dot(out) > 0.0:  # along the rim, not over it
			go -= out.normalized() * go.dot(out.normalized())
			go = go.normalized() if go.length() > 0.1 else out.normalized().cross(Vector3.UP) * side
			go -= out.normalized() * 0.6
		go = _on_ground(hero, go.normalized()) if go.length() > 0.1 else Vector3.ZERO
		pad.move = _stick(go, hero.cam_yaw)
		if OS.get_cmdline_user_args().has("--watch") and int(t * 60.0) % 120 == 0:
			print("   hit watch: %d s %s %d%%, goal %s %.1f m, hero %s %.1f m out, %d q, left %s, at %s, he at %s" % [t, st, 100 * boss.hp / boss.max_hp, goal.name, dist, hero.state, out.length(), hearts, goal.get("left"), hero.global_position.round(), boss.global_position.round()])
		if pad.held.has("skill") and t >= next_throw - 0.6:
			pad.held.erase("skill")
		if hero.hero_id == "teks" and (strike or soon < 0.55) and dist < 6.0 and not hero.kit.ward_active() \
				and hero.vitals.focus.value >= hero.kit.spell_cost("ward") and t >= next_throw:
			pad.tap("skill")
			pad.held["skill"] = true
			casts += 1
			next_throw = t + 1.0
		if dodge and t >= next_dodge:
			pad.tap("dodge")
			next_dodge = t + 0.6
		elif hero.hero_id == "totoy" and flee == Vector3.ZERO and dist > 3.0 and dist < 9.0 and t >= next_throw:
			pad.tap("skill")  # out of the stick's reach: the lid
			next_throw = t + 1.6
		elif flee == Vector3.ZERO and soon > 0.4 and dist < reach + 1.2 and t >= next_hit:
			pad.tap("attack_light")
			next_hit = t + 0.34
	if brawl:
		return _say_brawl("time up", t)
	return _say(n, "nobody won, %d%% left" % int(100.0 * boss.hp / boss.max_hp), t, states)


## Where to go to get away from what is coming, or ZERO; sets `dodge` when it is time to roll.
func _danger(hero, st: String, tell: float, strike: bool) -> Vector3:
	var at: Vector3 = hero.global_position
	var off := _flat(at - boss.global_position)
	var away := off.normalized() if off.length() > 0.1 else Vector3.BACK
	for n in boss.get_parent().get_children():
		if n.is_queued_for_deletion():
			continue
		if n.has_method("touches") and "_r" in n:  # a shock ring: roll in through it
			var d := _flat(n.global_position - at)
			var gap: float = d.length() - n._r
			if gap > 0.0 and gap < 1.25 and d.length() < n.reach + 0.4:
				dodge = true
				return d.normalized()
		elif n.has_method("add_visual") and n.team == "enemy":  # a shot
			var d := _flat(at - n.global_position)
			var side_on: Vector3 = d - n.dir * d.dot(n.dir)
			if d.dot(n.dir) > 0.0 and d.length() < 2.1 and side_on.length() < 0.9:
				dodge = true
				return _flat(n.dir).cross(Vector3.UP).normalized() * (1.0 if side_on.dot(n.dir.cross(Vector3.UP)) >= 0.0 else -1.0)
	for w in get_nodes_in_group("lake_wave"):
		var here: Vector3 = w.to_local(at)
		if here.z > w._crest.position.z + 0.8:
			continue
		var best := INF
		for g in w.gaps:
			if absf(g - here.x) < absf(best):
				best = g - here.x
		if absf(best) > w.GAP * 0.5 - 0.7:
			dodge = absf(here.z - w._crest.position.z) < 1.3
			return _flat(w.global_basis.x).normalized() * signf(best)
	for g in [["falling_branch", 2.3], ["dark_burst", 0.0]]:
		for n in get_nodes_in_group(g[0]):
			var d := _flat(at - n.global_position)
			var wide: float = g[1] if g[1] > 0.0 else n.radius() + 0.6
			if d.length() < wide and not (n.has_method("has_landed") and n.has_landed()):
				return d.normalized() if d.length() > 0.2 else away.cross(Vector3.UP) * side
	var v := _flat(boss.velocity)
	if v.length() > 8.0 and off.length() < 4.6 and off.dot(v) > 0.0 and st != "charge" and st != "dash":  # he comes in fast
		var aside: Vector3 = v.normalized().cross(Vector3.UP)
		dodge = true
		return aside * (1.0 if off.dot(aside) >= 0.0 else -1.0)
	for e in get_nodes_in_group("enemies"):  # somebody else is about to charge through here, or is
		if e != boss and "stunned" in e and e.is_alive() and (str(e.state()) == "windup" and e._state_time > REACT + late or str(e.state()) == "attack"):
			var ahead: Vector3 = e._forward()
			var d := _flat(at - e.global_position)
			var from: Vector3 = d - ahead * d.dot(ahead)
			if d.dot(ahead) > 0.0 and d.length() < 16.0 and from.length() < 1.9:
				dodge = str(e.state()) == "attack" and d.length() < 5.0
				return from.normalized() if from.length() > 0.1 else ahead.cross(Vector3.UP) * side
	for e in get_nodes_in_group("enemies"):  # a helper winds up
		if e == boss or not e.is_alive():
			continue
		var d := _flat(at - e.global_position)
		if str(e.state()) == "attack" and d.length() < (5.5 if e.elite else 4.5):  # still swinging: stay out of it
			return d.normalized()
		if str(e.state()) == "dive" and d.length() < 5.0 and e._state_time < 0.7:  # out of its line
			var line := _flat(e.velocity)
			if line.length() > 1.0 and d.dot(line) > 0.0:
				line = line.normalized()
				var off_line: Vector3 = d - line * d.dot(line)
				if off_line.length() < 1.6:
					dodge = d.length() < 3.2
					return off_line.normalized() if off_line.length() > 0.1 else line.cross(Vector3.UP) * side
		if str(e.state()) == "windup":
			var t: float = e._state_time
			if d.length() < (5.5 if e.elite else 4.0) and t > REACT + late:
				dodge = t > _windup(e) - 0.08
				return d.normalized()
	if st == "pulse" and "_pulse_ball" in boss:  # what the game says to do: a heavy blow from behind
		var back: Vector3 = boss.global_position - boss._forward() * 1.7
		var to := _flat(back - at)
		if to.length() < 0.7:
			pad.tap("attack_heavy")
			return -away * 0.3
		return to.normalized() if off.dot(boss._forward()) < 0.0 else (to.normalized() + away.cross(Vector3.UP) * side * 1.2 + away * 0.4)
	if st == "rise" and "_rise_left" in boss:  # they come up where the hero stands: never stand
		return (away.cross(Vector3.UP) * side + away * (0.4 if off.length() < 6.0 else -0.2)).normalized()
	if tell > REACT + late or strike or st == "dive":
		match st:
			"wind_charge", "turn", "charge", "wind_dash", "dash" when "_lane_dir" in boss:
				var lane: Vector3 = boss._lane_dir
				var from: Vector3 = off - lane * off.dot(lane)
				dodge = (strike or soon < 0.05) and from.length() < 1.6
				if from.length() < 1.75:
					return from.normalized() if from.length() > 0.1 else lane.cross(Vector3.UP) * side
				return Vector3.ZERO
			"screech", "dive" when "dive_target" in boss:  # he and his doubles all go for where the hero stood when he screeched
				var d := _flat(at - boss.dive_target)
				dodge = st == "dive" and off.length() < 3.0
				return d.normalized() if d.length() > 0.3 else away.cross(Vector3.UP) * side
			"wind_stomp", "wind_slam":
				if soon < 0.05 and off.length() < 3.0:  # right on top of him: roll as it lands
					dodge = true
					return -away
				return Vector3.ZERO
			"wind_branch", "wind_smoke", "wind_wave", "wave", "stomp", "slam", "pulse":
				return Vector3.ZERO  # what comes of it is seen above; until then it is a chance to hit him
		dodge = (strike or soon < 0.08) and off.length() < 6.0
		if off.length() < 6.0:
			return away + away.cross(Vector3.UP) * side * 0.6
	if st == "charge":
		for s in get_nodes_in_group("silhouette"):
			var o := _flat(at - s.global_position)
			var from: Vector3 = o - s.lane_dir * o.dot(s.lane_dir)
			if o.dot(s.lane_dir) > 0.0 and from.length() < 1.2:
				return from.normalized()
	for s in get_nodes_in_group("arena_smoke"):
		if s.is_thick() and s.covers(at):
			var o := _flat(at - s.global_position)
			return s.lane_dir * o.dot(s.lane_dir) - o
	if _foul(at):  # bad ground: the shortest way off it
		for reach in [1.5, 3.0, 4.5, 6.0]:
			var best_way := Vector3.ZERO
			for k in 12:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0)
				var there: Vector3 = at + way * reach
				if not _foul(there) and _flat(there - home).length() < float(LIMIT.get(lvl.layout.id, 40.0)) \
						and (best_way == Vector3.ZERO or way.dot(-away) > best_way.dot(-away)):
					best_way = way
			if best_way != Vector3.ZERO:
				return best_way
	return Vector3.ZERO


## Hari's corrupted floor (and World 6's).
func _foul(p: Vector3) -> bool:
	for c in get_nodes_in_group("corruption"):
		if c.is_spread() and c.holds(p):
			return true
	return false


## `go`, turned as little as needed for there to be floor under the next steps (or the whole roll).
func _on_ground(hero, go: Vector3) -> Vector3:
	for reach in ([3.6, 1.3] if dodge else [1.3]):
		for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]:
			var way: Vector3 = go.rotated(Vector3.UP, turn * side)
			var ok := true
			for k in [0.5, 1.0]:
				var p: Vector3 = hero.global_position + way * reach * k
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.2, 1)
				ok = ok and not hero.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and not _water(hero, p)
			if ok:
				return way
		dodge = false
	return Vector3.ZERO


## Deep water: solid to a ray, but nobody can stand in it.
func _water(hero, p: Vector3) -> bool:
	var l = hero.layout
	if l == null or str(l.cell_at(floori(p.x / l.cell), floori(p.z / l.cell)).get("piece", "")) != "water":
		return false
	for f in get_nodes_in_group("flood"):
		if f._drained and f._cells.has(Vector2i(floori(p.x / l.cell), floori(p.z / l.cell))):
			return false
	return true


## How long this wind-up lasts: the second swing of a pair comes sooner.
func _windup(e) -> float:
	var def: Dictionary = e._def_fast if "_fast_windup" in e and e._fast_windup else e._def
	return float(def.get("windup", 0.8))


func _phase() -> String:
	return str(boss.phase) if phased else "0"


## Puts the hero on open floor some steps from an ordinary level's guardian, with nothing else about.
func _meet(hero) -> void:
	if brawl and _flat(hero.global_position - home).length() < 12.0 and absf(hero.global_position.y - home.y) < 2.0:
		return  # close enough to walk
	for e in get_nodes_in_group("enemies"):
		if e != boss and not brawl:
			e.queue_free()
	for far in [6.0, 5.0, 4.0, 3.0]:
		for i in 16:
			var p: Vector3 = home + Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)) * far
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 0.6, 1)
			var sight := PhysicsRayQueryParameters3D.create(home + Vector3.UP * 0.8, p + Vector3.UP * 0.8, 1)
			var space: PhysicsDirectSpaceState3D = hero.get_world_3d().direct_space_state
			if not space.intersect_ray(ray).is_empty() and space.intersect_ray(sight).is_empty():
				hero.global_position = p + Vector3.UP * 0.2
				hero.last_safe = hero.global_position
				lvl.respawn = Transform3D(Basis(), hero.global_position)
				return


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## What keeps the boss safe comes first; then him.
func _target(hero) -> Node3D:
	var best: Node3D = boss
	var near := 14.0
	for g in ["root_knot", "seal_point", "bell_anchor"]:
		for n in get_nodes_in_group(g):
			if not is_instance_valid(n) or n.is_queued_for_deletion():
				continue
			if n.has_method("is_broken") and n.is_broken() or n.has_method("is_rung") and n.is_rung():
				continue
			if n.has_method("is_alive") and not n.is_alive():
				continue
			var d: float = n.global_position.distance_to(hero.global_position)
			if d < near:
				near = d
				best = n
	if best == boss:  # a helper of his who comes close
		near = 4.0
		for n in get_nodes_in_group("enemies"):
			var d: float = n.global_position.distance_to(hero.global_position)
			if n != boss and n.is_alive() and d < near:
				near = d
				best = n
	return best


func _stick(dir: Vector3, yaw: float) -> Vector2:
	var v := dir.rotated(Vector3.UP, -yaw)
	return Vector2(v.x, v.z)


func _say(n: int, what: String, t: float, states: Dictionary) -> bool:
	var parts := []
	for k in states:
		if states[k] >= 1.0:
			parts.append("%s %d" % [k, int(states[k])])
	print("FIGHT %s %s try %d: %s, %d s, %d hits %s, %d falls%s   | %s" % [lvl.layout.id, lvl.hero.hero_id, n, what, int(t), taken, hurts, falls, ", %d wards" % casts if casts > 0 else "", ", ".join(parts)])
	return what == "WON"


func _kind(e) -> String:
	return str(e.kind) if "kind" in e else str(e.get_script().get_global_name())


func _say_brawl(what: String, t: float) -> bool:
	print("LEVEL %s %s: %s, %d s, %d beaten, %d falls %s, quarters lost %s, no way through %s" % [lvl.layout.id, lvl.hero.hero_id, what, int(t),
			beaten, lvl.result.deaths if lvl.result != null else 0, fell_to, by_kind, stuck])
	return true
