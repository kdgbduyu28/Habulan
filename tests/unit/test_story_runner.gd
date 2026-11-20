extends GutTest

const STORY := {"scenes": [
	{"id": "one", "trigger": "arrive_barrio", "requires": [], "sets": ["arrived"], "lines": []},
	{"id": "two", "trigger": "talk:lolo_kanor", "requires": ["arrived"], "sets": ["met"], "lines": []},
	{"id": "three", "trigger": "talk:lolo_kanor", "requires": [], "sets": [], "lines": []},
]}

const SLICE_TRIGGERS := ["arrive_barrio", "talk:aling_nena", "talk:lolo_kanor",
	"enter:punso_ng_duwende", "boss_defeated:punso_ng_duwende", "enter:kweba_sa_sapa",
	"side_room:kweba_sa_sapa", "boss_defeated:kweba_sa_sapa"]


func test_returns_unseen_matching_scene() -> void:
	var h := HeroState.new("mage")
	assert_eq(StoryRunner.scene_for(STORY, h, "arrive_barrio").id, "one")
	assert_eq(StoryRunner.scene_for(STORY, h, "enter:nowhere"), {})


func test_skips_seen() -> void:
	var h := HeroState.new("mage")
	StoryRunner.mark_seen(h, StoryRunner.scene_for(STORY, h, "arrive_barrio"))
	assert_eq(StoryRunner.scene_for(STORY, h, "arrive_barrio"), {})


func test_requires_flags() -> void:
	var h := HeroState.new("mage")
	# "two" needs "arrived", so the unconditioned "three" plays first.
	assert_eq(StoryRunner.scene_for(STORY, h, "talk:lolo_kanor").id, "three")
	h.story_flags["arrived"] = true
	assert_eq(StoryRunner.scene_for(STORY, h, "talk:lolo_kanor").id, "two")


func test_mark_seen_sets_flags() -> void:
	var h := HeroState.new("mage")
	StoryRunner.mark_seen(h, STORY.scenes[0])
	assert_true(h.story_seen.has("one"))
	assert_true(h.story_flags.has("arrived"))


func test_every_scene_has_2_to_5_lines() -> void:
	for c in Roster.CLASS_IDS:
		for scene in Db.story(c).scenes:
			assert_between(scene.lines.size(), 2, 5, "%s/%s" % [c, scene.id])
			for line in scene.lines:
				assert_ne(str(line.text), "", "%s/%s empty line" % [c, scene.id])


func test_each_hero_covers_slice_triggers() -> void:
	for c in Roster.CLASS_IDS:
		var triggers: Array = []
		for scene in Db.story(c).scenes:
			triggers.append(scene.trigger)
		for t in SLICE_TRIGGERS:
			assert_has(triggers, t, "%s missing %s" % [c, t])


func test_scene_ids_unique_across_heroes() -> void:
	var ids := {}
	for c in Roster.CLASS_IDS:
		for scene in Db.story(c).scenes:
			assert_false(ids.has(scene.id), "duplicate id %s" % scene.id)
			ids[scene.id] = true
