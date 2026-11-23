class_name BossFight
extends Node
## The boss encounter of a stage (layout.boss "aswang_queen" or "aswang_matriarch").
## Stage owns one. When the hero passes layout.boss_x it locks the camera to the boss
## arena, shows the banner, spawns the boss and the boss bar (updated on every hit); the
## first time 1-B's queen triggers, the `pre_boss` dialogue plays first. On the boss's death:
## spawner.clear_all(boss) (removes the brood, not the dying boss, which plays its die
## animation and frees itself), a coin burst (credited to the run, see Stage.coin_burst), bar
## hidden; then either the stage clears once the die animation is over (reward_room false) or
## the camera unlocks and a chest waits a short run to the right (touch or shoot it to clear). If the hero dies mid-fight, the fight is
## reset (boss removed, camera unlocked) and re-triggers when he runs back.

const NAMES := {"aswang_matriarch": "ASWANG MATRIARCH", "aswang_queen": "ASWANG QUEEN"}
const CHEST_RUN := 380.0
const BURST_COINS := 14

enum S { WAITING, INTRO, FIGHT, REWARD, DONE }

var stage: Stage
var state := S.WAITING
var boss: Enemy
var chest: Chest
var _clear_wait := -1.0   # >= 0: seconds until the stage clear fires (needs the hero alive and playing)


func setup(p_stage: Stage) -> void:
	stage = p_stage


func is_fight_active() -> bool:
	return state == S.INTRO or state == S.FIGHT


func _physics_process(delta: float) -> void:
	if stage == null or stage.hero == null or stage.layout.boss == "":
		return
	if _clear_wait >= 0.0:
		_clear_wait -= delta
		if _clear_wait < 0.0 and stage.flow.is_playing() and not stage.hero.dead:
			_clear_wait = -1.0
			stage._on_boss_defeated()
			return
		if _clear_wait < 0.0:
			_clear_wait = 0.0   # hero is down: retry next frame, he respawns and then it clears
	if state == S.WAITING and not stage.hero.dead and stage.flow.is_playing() \
			and stage.hero.global_position.x >= stage.layout.boss_x:
		_trigger()


func _trigger() -> void:
	state = S.INTRO
	var lay := stage.layout
	var cam := stage.camera
	# Left bound never behind the trigger, even on wide screens (view_w > 1280).
	cam.lock_arena(minf(lay.boss_x - 40.0, lay.length - cam.view_w()), lay.length)
	stage.touch.release_all()
	stage.hud.banner(str(NAMES.get(lay.boss, lay.boss.to_upper())))
	Audio.sfx("death")
	if lay.boss == "aswang_queen" and not Game.save.seen.has("pre_boss"):
		Game.save.seen["pre_boss"] = true
		Game.persist()
		await DialogueBox.show_lines(stage, _lines("pre_boss"))
		if state != S.INTRO:
			return   # reset while the dialogue was up
	_spawn_boss()


static func _lines(id: String) -> Array:
	var v: Variant = Db.dialogue().get(id, [])
	return v if v is Array else []


func _spawn_boss() -> void:
	var lay := stage.layout
	var right := lay.length - 160.0
	var at := Vector2(right, -140.0)
	var top := lay.ground_top(right)
	if Db.enemy(lay.boss).get("flying", false) != true and top != INF:
		at = Vector2(right, top)
	boss = stage.spawner.spawn_enemy(lay.boss, at)
	if boss == null:
		return
	if Db.enemy(lay.boss).get("flying", false) != true:
		boss.rise()
	boss.hp_changed.connect(_on_boss_hp)
	boss.died.connect(_on_boss_died)
	stage.hud.show_boss(str(boss.def.get("name", lay.boss)), boss.max_hp)
	state = S.FIGHT


func _on_boss_hp(hp: int, _max_hp: int) -> void:
	stage.hud.set_boss_hp(hp)


func _on_boss_died(enemy: Enemy) -> void:
	if state != S.FIGHT:
		return
	var at := enemy.global_position
	stage.spawner.clear_all(enemy)
	stage.coin_burst(at, BURST_COINS)
	stage.hud.hide_boss()
	Audio.sfx("confirm")
	if stage.layout.reward_room:
		state = S.REWARD
		_open_reward_room.call_deferred()   # we are inside a physics callback: no Area2D here
	else:
		state = S.DONE
		_clear_wait = Enemy.DIE_TIME


func _open_reward_room() -> void:
	state = S.REWARD
	stage.camera.unlock()
	var lay := stage.layout
	var x := clampf(stage.hero.global_position.x + CHEST_RUN, 0.0, lay.length - 80.0)
	var top := lay.ground_top(x)
	if top == INF:
		top = 600.0
	chest = Chest.new()
	chest.position = Vector2(x, top)
	stage.pickup_root.add_child(chest)
	chest.opened.connect(_on_chest)
	stage.hud.show_go()


func _on_chest() -> void:
	if state != S.REWARD:
		return
	state = S.DONE
	stage.coin_burst(chest.global_position + Vector2(0.0, -60.0), 8)
	_clear_wait = 0.5


## Stage.hero_died: abandon a fight in progress so respawn is clean.
func on_hero_died() -> void:
	if not is_fight_active():
		return
	if boss != null and is_instance_valid(boss):
		boss.remove_silently()
	boss = null
	stage.spawner.clear_all()
	stage.hud.hide_boss()
	stage.camera.unlock()
	state = S.WAITING
