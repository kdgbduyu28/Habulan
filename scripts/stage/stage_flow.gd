class_name StageFlow
extends Node
## The run loop around a Stage: death and respawn, game over, stage clear and pause.
## Stage owns one of these. Death is counted exactly once per fall or HP-out because Hero.kill
## only emits `died` once until respawn().

const DEATH_DELAY := 0.9   # HP out: let the die animation play
const FALL_DELAY := 0.4    # fell into a gap

enum State { PLAY, DEAD, GAME_OVER, RESULT }

var stage: Stage
var state := State.PLAY

var _wait := 0.0
var _pause_menu: PauseMenu
var _over: GameOverPanel
var _left := false


func setup(p_stage: Stage) -> void:
	stage = p_stage
	process_mode = Node.PROCESS_MODE_PAUSABLE


func is_playing() -> bool:
	return state == State.PLAY


## True while the timer (run.elapsed) should advance.
func is_running() -> bool:
	return state == State.PLAY or state == State.DEAD


func is_pause_open() -> bool:
	return _pause_menu != null


# --- death / respawn / game over -------------------------------------------------------------

## Connected to Stage.hero_died.
func on_hero_died() -> void:
	if state != State.PLAY:
		return
	var run := stage.run
	var fell := stage.hero.global_position.y > StageLayout.KILL_PLANE_Y
	Audio.sfx("death")
	stage.touch.release_all()
	if run.lose_life():
		state = State.GAME_OVER
	else:
		state = State.DEAD
	_wait = FALL_DELAY if fell else DEATH_DELAY


func _physics_process(delta: float) -> void:
	if state != State.DEAD and state != State.GAME_OVER:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if state == State.DEAD:
		respawn()
	else:
		_show_game_over()


## Stands the hero up at the last checkpoint with full HP and fresh abilities.
func respawn() -> void:
	var s := stage
	var x := s.run.checkpoint_x if s.run.checkpoint_x > 0.0 else Stage.HERO_START_X
	var pos := s.layout.respawn_point(x)
	var idx := s.spawner.arena_index()
	if idx >= 0:
		var a: Dictionary = s.layout.arenas[idx]
		if pos.x >= float(a.get("from", 0.0)) and pos.x <= float(a.get("to", 0.0)):
			s.spawner.restart_current_wave()
		else:
			s.spawner.abort_arena()
	if not s.camera.locked:
		s.camera.left = CameraMath.forward_left(0.0, pos.x, s.camera.view_w())
	s.hero.respawn(pos)
	s.hero.min_x = s.camera.min_x()
	s.hero.max_x = s.camera.max_x()
	var kit := s.hero.kit as HeroKit
	if kit != null:
		kit.reset_for_respawn()
	s.touch.release_all()
	state = State.PLAY


func _show_game_over() -> void:
	var s := stage
	var save := Game.save
	var wallet := save.coins if save != null else 0
	_over = GameOverPanel.new().configure(s.run.continue_cost(), s.run.can_continue(wallet),
		s.run.coins + wallet)
	s.add_child(_over)
	_over.continue_pressed.connect(_on_continue)
	_over.restart_pressed.connect(func(): _restart("fail"))
	_over.quit_pressed.connect(func(): _quit("fail"))
	s.touch.release_all()
	get_tree().paused = true
	_wait = 0.0
	# state stays GAME_OVER; the panel owns the screen


func _on_continue() -> void:
	if state != State.GAME_OVER or _over == null:
		return
	if not Game.pay_continue():
		Audio.sfx("error")
		return
	Audio.sfx("confirm")
	_over.queue_free()
	_over = null
	get_tree().paused = false
	respawn()   # pay_continue gave the run 3 lives back


# --- clear ---------------------------------------------------------------------------------------

## Settles the run as a clear and shows the result panel.
func clear_stage() -> void:
	if state != State.PLAY:
		return
	state = State.RESULT
	var s := stage
	s.touch.release_all()
	s.spawner.clear_all()
	s.hud.hide_boss()
	var result := Game.finish_stage("clear")
	Audio.sfx("confirm")
	var panel := ResultPanel.new().configure(result, s.layout.stage_name)
	s.add_child(panel)
	panel.continue_pressed.connect(_leave_once)
	get_tree().paused = true


# --- pause ---------------------------------------------------------------------------------------

func open_pause() -> void:
	if state == State.GAME_OVER or state == State.RESULT or _pause_menu != null:
		return
	if not get_tree().get_nodes_in_group(DialogueBox.OPEN_GROUP).is_empty():
		return   # a dialogue is up: don't stack the pause menu over it
	stage.touch.release_all()
	get_tree().paused = true
	_pause_menu = PauseMenu.new()
	stage.add_child(_pause_menu)
	_pause_menu.resume_pressed.connect(resume)
	_pause_menu.restart_pressed.connect(func(): _restart("quit"))
	_pause_menu.quit_pressed.connect(func(): _quit("quit"))


func resume() -> void:
	if _pause_menu == null:
		return
	_pause_menu.queue_free()
	_pause_menu = null
	get_tree().paused = false


# --- leaving -------------------------------------------------------------------------------------

func _leave_once() -> void:
	if _left:
		return
	_left = true
	Game.reopen_map = true
	Game.go_lobby()


func _restart(outcome: String) -> void:
	if _left:
		return
	_left = true
	var id := stage.run.stage_id
	Game.finish_stage(outcome)
	Game.start_stage(id, true)


func _quit(outcome: String) -> void:
	if _left:
		return
	_left = true
	Game.finish_stage(outcome)
	Game.go_lobby()
