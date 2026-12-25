class_name Vitals
extends RefCounted
## Player hearts (counted in quarters: 1 heart = 4 quarters) and stamina. Pure logic, no nodes.

## Default stamina maximum; the Loadout sets `stamina_max` per level.
const STAMINA_MAX := 100.0
const REGEN := 40.0
const REGEN_DELAY := 0.8

var max_quarters := 12
var quarters := 12
var taken_mult := 1.0
## The part of a quarter the last hits rounded away (-0.5 to 0.5): the next one settles it, so
## "8% less" is 8% less over a fight.
var _owed := 0.0
var stamina_max := STAMINA_MAX
var stamina := STAMINA_MAX
## Boy Teks only: Hero.setup creates it for the "teks" kit; null for the other heroes.
var focus: Focus = null
## Stamina regen multiplier while a kakanin boost lasts (boost_regen).
var regen_mult := 1.0

## Seconds since the last spend. Starts past the delay so a fresh Vitals regenerates at once.
var _since_spend := REGEN_DELAY
var _boost_t := 0.0


## Hero damage: scaled by taken_mult, to the nearest quarter with the rest carried over, at least 1 (0 or less deals 0). Returns the quarters
## actually taken (fewer if health was lower than the hit).
func damage(q: int) -> int:
	if q <= 0:
		return 0
	var exact := q * taken_mult + _owed
	var amount := maxi(1, roundi(exact))
	_owed = clampf(exact - amount, -0.5, 0.5)
	var taken := mini(amount, quarters)
	quarters = maxi(0, quarters - taken)
	return taken


## Removes exactly q quarters, ignoring taken_mult (e.g. falling out of the world).
func lose(q: int) -> void:
	if q <= 0:
		return
	quarters = maxi(0, quarters - q)


func heal(q: int) -> void:
	if q <= 0:
		return
	quarters = mini(max_quarters, quarters + q)


## Restores full hearts and full stamina (and full focus when the hero has it).
func refill() -> void:
	quarters = max_quarters
	stamina = stamina_max
	_since_spend = REGEN_DELAY
	if focus != null:
		focus.refill()


func is_dead() -> bool:
	return quarters <= 0


func can_spend(cost: float) -> bool:
	return stamina >= cost


## Takes cost stamina and resets the regen timer. Returns false, with no change, when short.
func spend(cost: float) -> bool:
	if cost < 0.0:
		return false
	if not can_spend(cost):
		return false
	stamina -= cost
	_since_spend = 0.0
	return true


## Takes up to `amount` (sprinting), pausing the regen like a spend. False once none is left.
func drain(amount: float) -> bool:
	stamina = maxf(0.0, stamina - maxf(0.0, amount))
	_since_spend = 0.0
	return stamina > 0.0


## Regen runs `mult` times faster for `seconds` (the kakanin snack).
func boost_regen(mult: float, seconds: float) -> void:
	regen_mult = maxf(1.0, mult)
	_boost_t = maxf(0.0, seconds)


## Only the part of delta past REGEN_DELAY regenerates, capped at stamina_max.
func tick(delta: float) -> void:
	if _boost_t > 0.0:
		_boost_t -= delta
		if _boost_t <= 0.0:
			regen_mult = 1.0
	var before := _since_spend
	_since_spend += delta
	var regen_time := _since_spend - maxf(before, REGEN_DELAY)
	if regen_time > 0.0:
		stamina = minf(stamina_max, stamina + regen_time * REGEN * regen_mult)
