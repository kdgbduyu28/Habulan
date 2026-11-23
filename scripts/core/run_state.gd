class_name RunState
extends RefCounted
## One stage attempt's run state: lives, coins, continues, checkpoints and tallies.
## Pure rules only; the stage feeds it events and reads it back.

const START_LIVES := 3
const MAX_LIVES := 9
const COINS_PER_LIFE := 100
const CONTINUE_BASE := 50

var stage_id := ""
var hero_id := ""
var lives := START_LIVES
var coins := 0            # spendable this run
var coins_collected := 0  # never decreases; drives extra lives
var deaths := 0
var continues := 0
var checkpoint_x := 0.0
var villagers_freed := 0
var kills := {}           # enemy id -> int
var secrets_found: Array = []
var crystals := 0
var elapsed := 0.0


func _init(p_stage_id: String = "", p_hero_id: String = "") -> void:
	stage_id = p_stage_id
	hero_id = p_hero_id


## Adds coins to the run. An extra life is granted each time the lifetime total
## (coins_collected) crosses a multiple of 100; spending coins never refunds lives.
## Returns the lives actually gained, capped so lives never exceed MAX_LIVES.
func add_coins(n: int) -> int:
	n = maxi(n, 0)
	var before := coins_collected
	coins += n
	coins_collected += n
	var earned := floori(float(coins_collected) / COINS_PER_LIFE) - floori(float(before) / COINS_PER_LIFE)
	var gained := 0
	if earned > 0 and lives < MAX_LIVES:
		gained = mini(earned, MAX_LIVES - lives)
	lives += gained
	return gained


## Counts a death and removes one life. Returns true when no lives remain.
func lose_life() -> bool:
	deaths += 1
	lives = maxi(lives - 1, 0)
	return lives == 0


func is_game_over() -> bool:
	return lives <= 0


## Cost of the next continue: 50, then 100, then 150 and so on.
func continue_cost() -> int:
	return CONTINUE_BASE * (continues + 1)


## True when run coins plus the saved wallet can cover the next continue.
func can_continue(wallet: int) -> bool:
	return coins + wallet >= continue_cost()


## Pays for a continue with run coins first, then the wallet. Returns the amount
## owed from the wallet. Callers check can_continue() first; this does not refuse.
func pay_continue(wallet: int) -> int:
	var cost := continue_cost()
	var from_run := mini(coins, cost)
	coins -= from_run
	lives = START_LIVES
	continues += 1
	return cost - from_run


## Moves the checkpoint forward only. Returns false for a checkpoint not ahead of the current one.
func reach_checkpoint(x: float) -> bool:
	if x <= checkpoint_x:
		return false
	checkpoint_x = x
	return true


func free_villager() -> void:
	villagers_freed += 1


func add_kill(enemy_id: String) -> void:
	kills[enemy_id] = int(kills.get(enemy_id, 0)) + 1


## Records a secret. Returns false if it was already found this run.
func find_secret(id: String) -> bool:
	if id in secrets_found:
		return false
	secrets_found.append(id)
	return true
