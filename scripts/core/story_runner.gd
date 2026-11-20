class_name StoryRunner
extends RefCounted
## Picks the next story scene for a hero. Triggers:
##   arrive_barrio, talk:<npc_id>, enter:<dungeon_id>, side_room:<dungeon_id>,
##   boss_defeated:<dungeon_id>
## A scene plays once per hero, only when all its `requires` flags are set.


static func scene_for(story: Dictionary, hero: HeroState, trigger: String) -> Dictionary:
	for scene in story.get("scenes", []):
		if scene.get("trigger", "") != trigger:
			continue
		if hero.story_seen.has(scene.get("id", "")):
			continue
		var ok := true
		for flag in scene.get("requires", []):
			if not hero.story_flags.has(flag):
				ok = false
				break
		if ok:
			return scene
	return {}


static func mark_seen(hero: HeroState, scene: Dictionary) -> void:
	if scene.is_empty():
		return
	hero.story_seen[scene.get("id", "")] = true
	for flag in scene.get("sets", []):
		hero.story_flags[flag] = true
