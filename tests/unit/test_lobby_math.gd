extends GutTest

var save: SaveGame


func before_each() -> void:
	save = SaveGame.new()


func test_power_color_green_at_or_above_recommendation() -> void:
	assert_eq(LobbyMath.power_color(25, 25), UiKit.OK)
	assert_eq(LobbyMath.power_color(40, 25), UiKit.OK)
	assert_eq(LobbyMath.power_color(24, 25), LobbyMath.AMBER)


func test_card_states_for_a_fresh_save() -> void:
	assert_eq(LobbyMath.card_state(save.progress, "1-1"), LobbyMath.CardState.OPEN)
	assert_eq(LobbyMath.card_state(save.progress, "1-2"), LobbyMath.CardState.LOCKED)
	assert_eq(LobbyMath.card_state(save.progress, "1-B"), LobbyMath.CardState.LOCKED)
	assert_eq(LobbyMath.card_state(save.progress, "2-1"), LobbyMath.CardState.COMING_SOON)
	assert_eq(LobbyMath.card_state(save.progress, "6-B"), LobbyMath.CardState.COMING_SOON)


func test_clearing_opens_the_next_card() -> void:
	save.progress.cleared["1-1"] = true
	assert_eq(LobbyMath.card_state(save.progress, "1-1"), LobbyMath.CardState.CLEARED)
	assert_eq(LobbyMath.card_state(save.progress, "1-2"), LobbyMath.CardState.OPEN)
	assert_true(LobbyMath.is_playable(LobbyMath.CardState.CLEARED))
	assert_false(LobbyMath.is_playable(LobbyMath.CardState.LOCKED))
	assert_false(LobbyMath.is_playable(LobbyMath.CardState.COMING_SOON))


func test_malformed_stage_id_is_coming_soon() -> void:
	assert_eq(LobbyMath.card_state(save.progress, "x"), LobbyMath.CardState.COMING_SOON)


func test_format_time() -> void:
	assert_eq(LobbyMath.format_time(0.0), "-")
	assert_eq(LobbyMath.format_time(75.4), "1:15")
	assert_eq(LobbyMath.format_time(9.0), "0:09")


func test_stats_row_averages_clear_times() -> void:
	var row := LobbyMath.stats_row({"attempts": 5, "clears": 2, "deaths": 3,
			"clear_time_total": 150.0, "best_time": 70.0, "heroes": {"nene": 4, "totoy": 1}})
	assert_eq(row.attempts, 5)
	assert_eq(row.avg, "1:15")
	assert_eq(row.best, "1:10")
	assert_eq(row.heroes, "Totoy 1  Nene 4  Teks 0")


func test_stats_row_empty() -> void:
	var row := LobbyMath.stats_row({})
	assert_eq(row.attempts, 0)
	assert_eq(row.avg, "-")
	assert_eq(row.best, "-")


func test_goal_target() -> void:
	assert_eq(LobbyMath.goal_target({"type": "free_villagers", "count": 10}), 10)
	assert_eq(LobbyMath.goal_target({"type": "stage_stars", "stars": 3}), 3)
	assert_eq(LobbyMath.goal_target({"type": "clear_stage"}), 1)


func test_has_claimable_follows_quest_state() -> void:
	Quests.refresh(save)
	assert_false(LobbyMath.has_claimable(save))
	save.progress.cleared["1-1"] = true
	Quests.refresh(save)
	assert_true(LobbyMath.has_claimable(save))


func test_skill_description_follows_rank() -> void:
	assert_eq(SkillsPanel.describe("special", {}, 3), "Holds 4 charges. Damage x1.2.")
	assert_eq(SkillsPanel.describe("skill", {"cd": 5.0}, 1), "Cooldown 5.0s. Damage x1.0.")


func test_reward_text() -> void:
	assert_eq(QuestsPanel.reward_text({"coins": 50, "crystals": 3}), "50 coins, 3 crystals")
	assert_eq(QuestsPanel.reward_text({}), "-")
	assert_eq(QuestsPanel.reward_text({"item_rarity": "rare"}), "rare gear")
