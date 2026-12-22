class_name HeroAnim
extends RefCounted
## Maps the hero's movement state, velocity and flags to the Figure's looping states. One-shots
## (attacks, throws, casts, hurt, dodge, death) are played by the kits and Hero._enter at the
## moment each action starts; Figure.locomote ignores this while one of them plays.

const RUN_SPEED := 4.0
const WALK_SPEED := 0.3
const JUMP_VY := 0.5


## The looping state for `hero` now: climb (ladder / ledge), push, the kit's holds (Totoy's
## guard -> block, Nene's aim -> aim, Teks's held spark -> cast_hold), jump / fall in the air,
## then crawl, run, walk or idle by flat speed.
static func state_for(hero: Hero) -> String:
	if hero == null:
		return "idle"
	match hero.state:
		Hero.State.LADDER, Hero.State.LEDGE:
			return "climb"
		Hero.State.PUSH:
			return "push"
		Hero.State.RIDE:
			return "jump"
	var k: Node = hero.kit
	if k != null and is_instance_valid(k):
		if k.has_method("is_guarding") and bool(k.call("is_guarding")):
			return "block"
		if k.has_method("is_aiming") and bool(k.call("is_aiming")):
			return "cast_hold" if k is TeksKit else "aim"
	if hero.state == Hero.State.AIR:
		return "jump" if hero.velocity.y > JUMP_VY else "fall"
	var flat := Vector3(hero.velocity.x, 0.0, hero.velocity.z).length()
	if hero.is_crawling():
		return "crawl" if flat > WALK_SPEED else "idle"
	if flat > RUN_SPEED:
		return "run"
	if flat > WALK_SPEED:
		return "walk"
	return "idle"
