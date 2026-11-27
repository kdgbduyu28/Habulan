# Habulan 3D — Plan 3: RPG layer + campfire lobby Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The game gets a home and a reason to replay:
- A 3D campfire lobby with the three heroes seated around the fire.
- A world map with level cards.
- One shared player level, plus gold and materials.
- Misteryosong Tao's fixed upgrades and charms, Ermitanyo's journal and quests.
- Save v3 with checkpoint resume.
- Full pause, settings and accessibility, and the full HUD.

The 2D-era economy goes away: roster items, loot rarity, stash, the old lobby and the 4
parked tests.

**Architecture:**
- Pure rules in `scripts/core/` (GUT-tested): `Profile` (level/XP), `Wallet`, `Upgrades`,
  `Charms`, `Loadout` (resolves what the hero brings into a level), `QuestBook`,
  `LevelResult` and `SaveGame` v3.
- The level reports a `LevelResult`, and `Game.finish_level()` applies it to the save.
- The lobby is a 3D scene built from the Plan 1 `Figure` placeholders, with a UI overlay
  made with `UiKit`.

**Tech Stack:** Godot 4.7.2, GDScript, Compatibility renderer, GUT.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md`. Read the
sections "Lobby", "NPCs", "RPG layer", "Dying and checkpoints", "Saving", "HUD and menus"
and "Anti-goals" (no monetization). Plans 1–2 are in `docs/superpowers/plans/`, and the
deferred items are in `docs/plan1-followups.md`.

## Global Constraints

Plans 1 and 2 Global Constraints still apply: engine, units, layers, input map, quarters,
stamina, focus, hit sources, originality, and the owner's build rule. The commit rules are
below. On top of those:

- **Owner's working rule:**
  - Implementers write code and tests but do not run Godot, GUT, smoke or exports.
  - The controller runs everything in Task 13, plus whenever the owner asks for a release.
- **Commits:** one local commit per task on `habulan-3d`, with the trailer
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never push or tag in Tasks 1–12.
- **Save:**
  - Path `user://habulan3.json`. This is a new key, so the live v0.1.0 save and the alpha
    saves are ignored rather than read.
  - `SaveGame.VERSION := 3`. A missing file starts a new game; an unreadable file is backed up
    to `.bak` and also starts new. These rules are kept from v2.
- **Player level:**
  - The cap is **24**. XP to the next level is `60 + 40 * (level - 1)`, so level 1→2 takes 60
    XP and 2→3 takes 100.
  - Each level above 1 gives **+5 max stamina**, **+5 max focus** and **+3 % damage dealt**.
    Hearts are not affected, since they come from heart containers and pieces.
- **XP sources:**

  | Source | XP |
  |---|---|
  | Level clear | first clear 40, replay 10 |
  | Hero extra | 25 |
  | Secret | 15 |
  | Quest | as listed in `quests.json` |
  | Ordinary enemy | 1 |
  | Elite | 10 |
  | Spirit nest | 30 |
  | Boss | 80 |

- **Currencies:** `gold` plus materials `wood`, `metal_scraps` and `spirit_dust`. World 1
  only uses these three.
- **Hearts:**
  - Start with 3 hearts (12 quarters). A heart container adds 4 quarters; 4 heart pieces make
    1 heart container.
  - The maximum is stored in the save as `max_quarters`.
- **Charms:** 1 slot at the start. Tao's "extra charm slot" upgrade raises it to 2.
- **Quick slots:** 1 at the start. Tao's "extra quick slot" raises it to 2. Quick items are
  consumables.
- **No monetization** (spec anti-goal): no energy, ads, IAP, daily rewards, gacha or timers.
  A purchase is never required for story progress.
- **Hero colours:** Totoy `#c8372d`, Nene `#e0a526`, Teks `#6b3fa0`. Ermitanyo `#7d6b4f`,
  Tao `#3c4a6b`.
- **World 1 level ids:** `1-1`, `1-2`, `1-3`, `1-4`, `1-D`, `1-B`. Their names come from the
  spec table: Old Footpath, Broken Bridge, Lantern Clearing, Abandoned Hamlet, Cursed Forest
  Shrine, Aswang. Their layouts arrive in Plan 4.
  - Until then, a card whose `data/levels/<id>.json` is missing shows "Coming soon" and
    can't be played.
  - A **"Dev rooms"** strip under World 1 lists `dev-room`, `dev-puzzles` and `dev-enemies`.
    They are playable, record stats, and never count as World 1 progress.

## Review Focus

1. **The app is killed mid-level.** On the next launch it offers "Resume at checkpoint", which
   brings back that level, hero, checkpoint, hearts, and anything found since the level
   started. "No" clears the record. Test: Task 1 `test_save.gd::test_resume_record_round_trip`
   and Task 9 `test_game_flow.gd::test_resume_offer_restores_checkpoint`.
2. **Quitting to the lobby mid-level keeps loot but doesn't clear the level.** Gold,
   materials, extras, secrets and quest steps are kept, and `cleared` is unchanged. Test:
   Task 4 `test_level_result.gd::test_quit_keeps_finds_not_clear`.
3. **Buying with exactly enough, or 1 short.** With exactly enough the buy succeeds and leaves
   0; one short, the button is disabled and nothing changes. Buying twice never charges
   twice, because upgrades are one-time. Test: Task 2
   `test_upgrades.gd::test_exact_and_short_funds`, `::test_cannot_buy_twice`.
4. **A save from an older or newer version, or a corrupted save.** An older one starts new
   without crashing, a corrupted one is backed up to `.bak`, and unknown keys from a newer
   save are kept and not lost on the next write. Test: Task 1
   `test_save.gd::test_unknown_keys_survive`.
5. **Changing hero on the level panel, then pressing PLAY.** The level starts with the hero
   on the panel, not the one in the lobby, and the lobby remembers it afterwards. Test:
   Task 8 `test_world_map.gd::test_panel_hero_change_is_used`.

---

## File map

**Delete**, along with their tests:
- `scripts/core/{roster,hero_state,stash,item,loot_roller,shop,tao,hero_stats,stat_block,combat_math,xp_curve,progress,quests}.gd`
- `scripts/lobby/` (all of it), `scenes/lobby.tscn`
- `data/{item_bases,affixes,shop}.json`
- the tests `tests/unit/{test_data,test_loot,test_rules,test_save,test_tao,test_quests,test_progress,test_lobby_math}.gd`
  (`test_data` and `test_save` are rewritten)

**Create:**
```
scripts/core/profile.gd          shared level / XP / hearts
scripts/core/wallet.gd           gold + materials
scripts/core/upgrades.gd         Tao's fixed stock: availability, buy, effects
scripts/core/charms.gd           owned + equipped charms, slots
scripts/core/loadout.gd          hero + profile + upgrades + charms -> numbers the level uses
scripts/core/quest_book.gd       accept / progress / complete / claim
scripts/core/level_result.gd     what a level run produced; apply(save)
scripts/core/campaign.gd         level unlocks, cards, extras slots, recommended level
scripts/core/save_game.gd        rewritten (v3)
scripts/lobby3d/lobby3d.gd       campfire scene + overlay
scripts/lobby3d/campfire.gd      fire, light flicker, seats
scripts/lobby3d/hero_card.gd
scripts/lobby3d/world_map.gd
scripts/lobby3d/level_panel.gd
scripts/lobby3d/journal_panel.gd
scripts/lobby3d/tao_panel.gd
scripts/lobby3d/equipment_panel.gd
scripts/lobby3d/settings_panel.gd
scripts/lobby3d/stats_panel.gd   hidden playtest stats
scripts/level/objects/chest.gd
scripts/level/objects/pickup.gd  gold / material / heart piece / heart container drops
scripts/ui/quick_items.gd        quick-slot use in a level
scripts/ui/compass.gd
scenes/lobby3d.tscn
data/upgrades.json, data/charms.json, data/consumables.json
tests/unit/test_{profile,wallet,upgrades,charms,loadout,quest_book,level_result,campaign,save}.gd
tests/integration/test_{game_flow,lobby3d,world_map,quick_items}.gd
```

**Rewrite:** `data/quests.json`, `data/worlds.json`, `data/dialogue.json` (keeping the
`intro`, `pre_boss` and `after_boss` ids), `data/heroes.json` (drop the 2D keys `base`,
`growth`, `abilities` and `powerups`).

**Modify:**
- `scripts/game/{game,main}.gd`
- `scripts/level/{level,hero,level_builder}.gd`, the kits, `enemies/*`
- `scripts/ui/{hud3d,pause_menu,touch_controls3d}.gd`
- `scripts/core/{db,level_layout,layout_validator}.gd`
- `tools/smoke.sh`, `project.godot` (autoloads)

---

### Task 1: Delete the 2D economy; Save v3, Profile, Wallet

**Interfaces:**
- `class_name Profile extends RefCounted`:
  - Fields: `level := 1`, `xp := 0`, `max_quarters := 12`, `heart_pieces := 0`.
  - Constants: `LEVEL_CAP := 24`.
  - `static func xp_to_next(level) -> int`.
  - `add_xp(n) -> int` returns levels gained; at the cap, extra XP is discarded.
  - `add_heart_piece() -> bool` is true when 4 pieces became a container: +4 max quarters.
  - `add_container()`.
  - `bonus_stamina() -> float`, `bonus_focus() -> float`, `damage_mult() -> float`.
  - `to_dict()` / `static from_dict()`.
- `class_name Wallet extends RefCounted`:
  - `const MATERIALS := ["wood", "metal_scraps", "spirit_dust"]`, `var gold := 0`,
    `var mats := {}`.
  - `add(kind, n)` where kind is "gold" or a material (unknown kinds warn and are ignored).
  - `can_afford(cost: Dictionary) -> bool` and `pay(cost) -> bool` (all or nothing).
  - Negatives are clamped. `to_dict()` / `from_dict()`.
- **`SaveGame` v3 fields:**
  - `profile`, `wallet`.
  - `upgrades: Dictionary` (id → true) and `charms: Dictionary` (`{"owned": {id: true},
    "equipped": {hero: [ids]}}`).
  - `consumables: Dictionary` (id → count) and `quick: Dictionary` (hero → [ids]).
  - `selected_hero := "totoy"`.
  - `cleared`, `extras`, `secrets`: each an id → true dictionary.
  - `quests: Dictionary`, `level_stats: Dictionary`, `bestiary`, `folklore`, `seen`.
  - `settings: Dictionary`, whose defaults are listed in Task 11.
  - `resume: Dictionary` (empty means none).
  - `_extra_keys: Dictionary` (unknown top-level keys kept and written back).
- `Game.SAVE_PATH := "user://habulan3.json"`.
  - Remove `Game.stats()`.
  - Add `Game.profile_loadout(hero_id) -> Loadout`, which is defined in Task 3. Until Task 3,
    make it a stub returning `null` that the Level tolerates.

- [ ] **Step 1:** Delete the files listed in the file map, and fix every reference. Grep for
  `Roster`, `Stash`, `HeroState`, `HeroStats`, `StatBlock`, `Tao.`, `Quests.`, `Progress`,
  `XpCurve`, `LootRoller`, `Item.`, `lobby.tscn` and `Db.item_bases` / `affixes` / `shop_entries`.
  - `main.gd`'s dev picker stays until Task 7.
  - `Roster.HERO_IDS` moves to `Db.HERO_IDS`. Update the validator, the tests and the solver.
- [ ] **Step 2: Tests**
  - `test_profile.gd`:
    - `test_xp_curve_values`: 60, 100, 140.
    - `test_add_xp_multi_level`
    - `test_cap_discards_xp`
    - `test_four_pieces_make_container`
    - `test_bonuses_per_level`: level 3 gives +10 stamina, +10 focus and ×1.06.
  - `test_wallet.gd`:
    - `test_pay_all_or_nothing`
    - `test_unknown_material_ignored`
    - `test_no_negative`
  - `test_save.gd`:
    - `test_round_trip_every_field`
    - `test_old_version_starts_new`
    - `test_corrupt_backed_up`
    - `test_unknown_keys_survive`
    - `test_resume_record_round_trip`
- [ ] **Step 3:** Rewrite `data/heroes.json` and `test_data.gd`: three heroes with
  name/colour/kit/kit_stats/puzzle, plus `role` and `blurb` (the card text from the spec
  table).
- [ ] **Step 4: Commit** `refactor: drop 2D economy; save v3 with profile and wallet`

### Task 2: Upgrades, charms and consumables (data + rules)

**Interfaces:**
- **`data/upgrades.json`:** a list of entries
  `{id, hero ("totoy"|"nene"|"teks"|"shared"), name, text, cost: {gold, wood?, metal_scraps?, spirit_dust?}, world: 1, effect: {...}}`.
  World 1 stock:

  | id | hero | effect | cost |
  |---|---|---|---|
  | `arnis_grip` (Reinforced arnis grip) | totoy | `light_damage` ×1.2 | gold 120, wood 4 |
  | `hardwood_stick` (Balanced hardwood stick) | totoy | `heavy_damage` ×1.25, `heavy_cost` −4 | gold 200, wood 6, metal_scraps 2 |
  | `riveted_rim` (Riveted lid rim) | totoy | `block_cost` −4, `lid_damage` ×1.25 | gold 180, metal_scraps 5 |
  | `strong_band` (Stronger band) | nene | `shot_speed` ×1.15, `pebble_damage` ×1.25 | gold 120, wood 3, metal_scraps 2 |
  | `better_pouch` (Improved pouch) | nene | `shot_cooldown` ×0.8 | gold 160, wood 4 |
  | `trick_pellets` (Trick pellets) | nene | `resin_time` ×1.5, `spark_damage` ×1.5 | gold 200, spirit_dust 4 |
  | `teks_focus` (Teks focus) | teks | `focus_max` +20 | gold 150, spirit_dust 4 |
  | `charm_pouch` (Expanded charm pouch) | teks | `charm_slots` +1 (shared effect, sold under Teks) | gold 220, wood 4, spirit_dust 3 |
  | `spell_efficiency` (Spell efficiency) | teks | spell costs ×0.8 | gold 200, spirit_dust 6 |
  | `long_ward` (Longer ward) | teks | `ward_time` +1.5 | gold 140, spirit_dust 3 |
  | `extra_quick_slot` (Extra quick slot) | shared | `quick_slots` +1 | gold 250, metal_scraps 4 |

- **`data/charms.json`:**
  - `heart_charm`: +1 heart while equipped (+4 quarters); gold 200, spirit_dust 5.
  - `iron_charm`: damage taken ×0.85; gold 180, metal_scraps 5.
  - `wind_charm`: dodge stamina −5; gold 150, wood 4.
  - Charms are sold by Tao and equipped per hero.
- **`data/consumables.json`:**
  - `rice_cake` (healing food): +4 quarters; gold 20.
  - `kakanin` (stamina snack): full stamina, plus stamina regen ×1.5 for 20 s; gold 25.
  - `lantern_oil`: no effect until Plan 4 (the Spirit Lantern), so hidden from stock.
  - `ward_salt` (temporary ward): absorbs the next hit within 30 s; gold 40.
  - The carry limit is 5 of each.
- **`class_name Upgrades`** (pure, static):
  - `stock(save, world) -> Array`
  - `can_buy(save, id) -> bool`: not owned, affordable, world unlocked.
  - `buy(save, id) -> bool`
  - `effects_for(save, hero_id) -> Dictionary`, the merged multipliers and adds.
  - `has_dot(save) -> bool`: true when something new is affordable.
- **`class_name Charms`** (pure):
  - `slots(save) -> int`
  - `equip(save, hero, id) -> bool`: it must be owned. When full, the oldest charm is
    replaced.
  - `unequip(save, hero, id)`
  - `equipped(save, hero) -> Array`
  - `buy(save, id) -> bool`
- **`Consumables`** (pure, inside `charms.gd` or its own file; implementer's choice):
  - `buy(save, id, n)`, `count(save, id)`
  - `use(save, id) -> bool` (decrements)
  - `assign_quick(save, hero, slot, id)`

- [ ] **Step 1: Tests**
  - `test_upgrades.gd`:
    - `test_stock_world1`: 11 entries.
    - `test_exact_and_short_funds`
    - `test_cannot_buy_twice`
    - `test_effects_merge_for_hero_only`
    - `test_shared_quick_slot`
  - `test_charms.gd`:
    - `test_equip_needs_owned`
    - `test_slot_limit_replaces_oldest`
    - `test_pouch_adds_slot`
    - `test_consumable_cap_5`
    - `test_use_decrements`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: Tao's fixed upgrades, charms and consumables`

### Task 3: Loadout: what a hero brings into a level

**Interfaces:**
- `class_name Loadout extends RefCounted`.
  - `static func build(save: SaveGame, hero_id: String) -> Loadout` fills:
    - `hero_id`
    - `kit_stats: Dictionary`: `heroes.json` kit_stats with the upgrade effects applied.
      Multipliers multiply and adds add. Spell costs use `spell_efficiency`.
    - `max_quarters`: profile plus a heart charm.
    - `stamina_max`: 100 + profile bonus.
    - `focus_max`: Teks only, 100 + profile + `teks_focus`.
    - `damage_mult`: from the profile.
    - `taken_mult`: the hero's `damage_taken_mult` × iron charm × difficulty (Story ×0.5).
    - `dodge_cost`
    - `quick: Array`: the hero's quick slot ids, cut to the slot count.
  - `static func default(hero_id)` is the same with an empty save. Tests, the CLI and the dev
    picker use it.
- `Vitals`:
  - Gains `stamina_max` (replacing the `STAMINA_MAX` constant at use sites; the constant
    stays as the default).
  - `Focus` gains `max_value`.
- `Hero.setup(id, layout, loadout: Loadout = null)` applies the loadout. With null it falls
  back to `Loadout.default(id)`.
- Every kit outgoing `HitInfo.damage` is multiplied by `loadout.damage_mult`, rounded, with a
  minimum of 1 when the base is above 0.

- [ ] **Step 1: Tests** in `test_loadout.gd`:
  - `test_default_matches_heroes_json`
  - `test_totoy_grip_multiplies_light`
  - `test_teks_focus_and_efficiency`
  - `test_heart_charm_adds_quarters`
  - `test_story_difficulty_halves_taken`
  - `test_quick_cut_to_slots`
  - In `test_hero_kits.gd`, add `test_loadout_reaches_kit_stats`.
- [ ] **Step 2:** Implement, and route `Level._spawn_hero` through `Game.profile_loadout`.
- [ ] **Step 3: Commit** `feat: loadout applies level, upgrades and charms to the hero`

### Task 4: LevelResult, pickups and chests

**Interfaces:**
- `class_name LevelResult extends RefCounted`:
  - `level_id`, `hero_id`, `outcome` (`"clear"` | `"quit"` | `"in_progress"`), `time`,
    `deaths`, `damage_taken_q`.
  - `gold`, `mats: Dictionary`, `xp`, `extras: PackedStringArray`, `secrets`,
    `heart_pieces`, `containers`, `kills: Dictionary` (kind → n), `consumables_used`.
  - `func apply(save: SaveGame) -> Dictionary` returns a summary
    `{xp, levels_gained, first_clear}`:
    - It always adds the finds, kills (bestiary too) and level_stats.
    - `outcome == "clear"` marks the level cleared and adds the clear XP (40 first, 10
      replay). The dev rooms (`Db.DEV_LEVELS`) never go into `cleared`.
    - Extras that were already found give no XP or reward a second time.
- **New marker types:** `chest` (`contents: {gold?, wood?, …, heart_piece?: bool}`, `hidden`
  bool) and `heart` (a container, boss reward).
  - `extra` markers get a `reward` in the same `contents` shape.
- **`Pickup`** (gold, material, heart piece or container) and **`Chest`** (interact to open:
  a lid tween, then it spills Pickups) are built by `LevelBuilder`.
  - Pickups are collected on touch, with a magnet within 1.5 m.
  - A collected pickup is recorded on `Level.result`.
- **Enemy drops:** `enemies.json` gets `gold: [min, max]` and `drop: {material: chance}`.
  - Imp `[1, 3]`, bat `[1, 2]`, husk `[3, 6]` with wood 0.3, elite `[15, 20]` with
    metal_scraps 1.0, wisp `[2, 4]` with spirit_dust 0.5.
  - The nest drops 25 gold, spirit_dust 3 and a heart piece.
  - Drops use `Game.rng`.
- `Level.result: LevelResult` is created on load.
  - On the clear panel, "Continue" calls `Game.finish_level(result)`.
  - Pause "Quit to lobby" sets outcome `"quit"` and calls the same.
- `Game.finish_level(r)`:
  - Applies the result, records quest events (Task 5) and clears `save.resume`.
  - Persists, then goes to the lobby with the result summary shown in a toast.

- [ ] **Step 1: Tests**
  - `test_level_result.gd`:
    - `test_first_clear_xp_and_cleared`
    - `test_replay_clear_xp_10`
    - `test_quit_keeps_finds_not_clear`
    - `test_extra_counted_once`
    - `test_dev_room_never_cleared`
    - `test_heart_pieces_to_container`
  - Integration in `test_puzzle_objects.gd`:
    - `test_chest_spills_and_pickups_collect`
    - `test_enemy_drop_goes_to_result`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: level results, chests, pickups and enemy drops`

### Task 5: Quest book and journal data

**Interfaces:**
- **`data/quests.json`:** an object of id →
  `{id, kind ("main"|"regional"|"trial"), title, text, giver ("ermitanyo"|"villager"), requires?: id, auto_accept?: bool, goal: {...}, reward: {gold?, xp?, wood?, …, charm?}}`.
- **Goal types:**
  - `clear_level {level}`
  - `clear_as {level, hero, no_damage?: bool}`
  - `find_extras {count}`
  - `defeat {kind, count}`
  - `collect {kind, count}` (materials or gold gathered in levels, not spent)
  - `buy_upgrade {count}`
- **World 1 content:**
  - Main quests `m1`…`m6`, one per World 1 level, in order. Each `requires` the previous one,
    is auto-accepted, and gives 60–120 xp plus gold.
  - Regional quests:
    - `r_imps`: defeat 15 forest_imp.
    - `r_wood`: collect 20 wood.
    - `r_extras`: find 3 extras.
  - Hero trials:
    - `t_totoy`: clear 1-1 as Totoy without damage.
    - `t_nene`: clear 1-2 as Nene without damage.
    - `t_teks`: clear 1-3 as Teks without damage.
  - Every reward is under 150 gold.
- **`class_name QuestBook`** (pure, static):
  - `state(save, id) -> {accepted, progress, done, claimed}`
  - `available(save) -> Array`: offered, not yet accepted.
  - `accept(save, id)`
  - `record(save, result: LevelResult) -> Array`: newly completed ids.
  - `record_event(save, {type, ...})` handles `buy_upgrade`.
  - `claim(save, id) -> Dictionary`: the reward applied through Wallet, Profile and Charms.
  - `has_dot(save) -> bool`: something can be claimed or accepted.
  - States follow the spec's flow: accept → journal → progress → complete → return to
    Ermitanyo (claim in the journal) → reward.
- **Bestiary:** `save.bestiary[kind] = kills`. Entries show after the first kill, with text
  from `enemies.json` `lore` (one line each, added for all 7 kinds).
- **Folklore pages:** a `folklore` marker type (pickup, `page` id). The page text lives in
  `data/folklore.json`; write 3 short original pages about the forest's halimaws.

- [ ] **Step 1: Tests** in `test_quest_book.gd`:
  - `test_main_chain_auto_accepts_next`
  - `test_trial_no_damage_fails_with_damage`
  - `test_defeat_counts_accumulate`
  - `test_claim_once`
  - `test_dot_when_claimable`
  - `test_dev_room_results_ignored_for_level_goals`
- [ ] **Step 2:** Implement and write the data.
- [ ] **Step 3: Commit** `feat: quest book, bestiary and folklore pages`

### Task 6: Campaign rules and world data

**Interfaces:**
- **`data/worlds.json`:**
  - Worlds 1–6 with names: The Haunted Forest, Duwende Village, Tikbalang Mountains, Kapre's
    Territory, The White Lady's Manor, and a 6th from the bible PDF
    (`docs/concept/HABULAN_RPG_Design_Bible.pdf`, world list). The implementer reads the PDF
    world list and uses the bible's names for all six, where they differ.
  - Each world has `boss` and `open` (only World 1).
  - World 1 has `levels: [{id, name, recommended, kind ("level"|"dungeon"|"boss")}]`.
    Recommended levels: 1-1 → 1, 1-2 → 1, 1-3 → 2, 1-4 → 2, 1-D → 3, 1-B → 4.
- **`class_name Campaign`** (pure):
  - `levels(world) -> Array`
  - `is_unlocked(save, id) -> bool`: 1-1 is always open, each level needs the previous one
    cleared, and 1-B needs 1-D.
  - `is_playable(id) -> bool`: the layout file exists.
  - `extras_slots(id) -> Dictionary`: hero → [{id, found}], read from the layout's `extra`
    markers. Empty when there is no layout.
  - `card(save, id) -> Dictionary` returns `{name, cleared, unlocked, playable, recommended, extras}`.
  - `dev_rooms() -> Array`.

- [ ] **Step 1: Tests** in `test_campaign.gd`:
  - `test_unlock_chain`
  - `test_boss_after_dungeon`
  - `test_missing_layout_not_playable`
  - `test_extras_slots_from_dev_puzzles`: totoy 1, nene 2, teks 1.
  - `test_dev_rooms_never_lock`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: campaign unlocks, level cards and world data`

### Task 7: 3D campfire lobby

**Interfaces:**
- **`scenes/lobby3d.tscn`** with `Lobby3D` (`scripts/lobby3d/lobby3d.gd`):
  - **The 3D scene:**
    - A night clearing with a floor disc 14 m across in `#3b4a3f`.
    - A ring of trees made from cone + cylinder primitives using `Toon`.
    - A campfire: stacked logs, a flame of emissive cones, and an OmniLight3D flickering
      ±15 % at random 0.08–0.2 s steps.
  - **Seats:** the three heroes sit around the fire (Plan 1 `Figure`, coloured per hero, with
    their kit props: Totoy's stick and lid, Nene's slingshot, Teks's cards and cape).
    Ermitanyo stands by the fire (`#7d6b4f`, with a staff), and Tao sits at a cart at the
    edge (`#3c4a6b`, hooded).
  - **Camera:** fixed, framing all of them, with a slow 2° sway.
  - **Selecting:** tap or click a hero (raycast against the figures' areas), or use the
    left/right keys or d-pad. The hero stands up (tween 0.3 s), and a gold glow ring and a
    "P1" Label3D appear. The choice goes to `save.selected_hero` and is persisted.
  - **Overlay (UiKit):**
    - Top bar: gold, wood/metal/dust, and the level + XP bar.
    - Hero card, bottom left: colour, portrait, name, role, blurb, and the owned upgrade names
      for that hero.
    - Right menu: Journal, Upgrades (Tao), Equipment, Settings, and Exit (hidden on web,
      `OS.has_feature("web")`). Red dots come from `QuestBook.has_dot` and `Upgrades.has_dot`.
    - A big **START ADVENTURE** button that opens the world map (Task 8).
  - Tapping Ermitanyo opens the Journal, and tapping Tao opens Upgrades.
  - The first visit plays dialogue `intro` once (`save.seen`).
- **Boot:** `main.gd` boots the lobby, unless `--level` was given on the CLI (smoke and tests
  go straight in). The dev picker is removed; the dev rooms live on the world map.
  `Game.go_lobby()` loads `lobby3d.tscn`.
- **Panels** are modal `UiKit` panels. Back, Esc or the Android back button closes the top
  one, and with none open shows the "Exit?" prompt (not on web).

- [ ] **Step 1: Tests** in `test_lobby3d.gd` (integration):
  - `test_three_heroes_and_two_npcs_present`
  - `test_select_hero_persists`
  - `test_exit_hidden_on_web` (fake the web check through a `Lobby3D.is_web` override var)
  - `test_intro_plays_once`
  - `test_start_opens_map`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: 3D campfire lobby with hero select`

### Task 8: World map and level panel

**Interfaces:**
- **`WorldMap`:**
  - Six world panels in a horizontal scroll.
  - World 1 is open: its 6 level cards each show the name, a done check, and one slot per
    hero extra. A slot is filled in the hero's colour, or empty with the hero's initial.
    A card is locked (padlock) or "Coming soon" when it isn't playable.
  - Worlds 2–6 show their name, a boss silhouette (a dark primitive) and "Coming soon".
  - A "Dev rooms" strip.
- **`LevelPanel`:**
  - Shows the name, "Recommended Lv X — you are Lv Y" (red when Y < X), and the extras slots.
  - It has a hero switcher (3 buttons); its choice is written to `save.selected_hero`.
  - **PLAY** calls `Game.play(level_id, hero_id)`. This sets the selection, persists, and
    starts the level with `Game.profile_loadout(hero)`.
- After a level, `Game.reopen_map` brings the player back to the map (as in the old flow).

- [ ] **Step 1: Tests** in `test_world_map.gd`:
  - `test_world1_cards_and_coming_soon`
  - `test_locked_until_previous_cleared`
  - `test_panel_hero_change_is_used`
  - `test_dev_rooms_playable`
  - `test_extras_slots_render_found`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: world map, level cards and level panel`

### Task 9: Pause, autosave and resume

**Interfaces:**
- **Pause menu:** Resume, Restart from checkpoint, Restart level, Settings (the same panel
  as the lobby's), and **Quit to lobby**. "Back to picker" is removed.
- **Autosave:**
  - On every checkpoint, `save.resume` is set to
    `{level_id, hero_id, checkpoint_id, quarters, result: r.to_dict()}` and persisted.
  - On level end and on lobby changes, the save is persisted.
- **Resume:** on launch, when `save.resume` is non-empty and the level is playable, the lobby
  shows "Resume <level name> at checkpoint?" with Resume / Discard.
  - Resume loads the level, places the hero at that checkpoint and restores the hearts.
    `Level.result` comes back from `result`. Picked-up chests, extras and pickups stay
    picked, because the builder skips markers already in the result.
  - Discard clears the record and persists.
- **Dying:** there are no lives. At 0 hearts the hero respawns at the last checkpoint with
  full hearts (already the case). Finds are kept, and a used consumable stays used.
- **Background:** `NOTIFICATION_APPLICATION_PAUSED` / focus out pauses, as in Plan 1, and also
  persists the resume record.

- [ ] **Step 1: Tests** in `test_game_flow.gd`:
  - `test_checkpoint_writes_resume`
  - `test_resume_offer_restores_checkpoint`
  - `test_discard_clears_resume`
  - `test_quit_to_lobby_applies_quit_result`
  - `test_collected_markers_not_rebuilt_on_resume`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: pause to lobby, autosave and checkpoint resume`

### Task 10: Full HUD, quick items and touch pause

**Interfaces:**
- **HUD:**
  - **Objective line**, top centre: the current main quest's `text`, or the level's
    `objective` key.
  - **Compass**, top centre under the line: a 160 px strip with an arrow toward the level's
    `objective` marker. That is a new marker type `objective` with `text`, so several can be
    set in order.
  - **Quick slot(s)**, bottom right above Skill: an icon with its count. `quick_1`/`quick_2`
    (or a touch tap) uses it through `QuickItems.use`: rice_cake heals, kakanin restores
    stamina, ward_salt arms the ward.
  - **Boss bar:** `HUD3D.show_boss(name, node)` reads `hp` / `max_hp`. Plan 4 calls it, and
    the nest calls it now.
  - **Damage numbers:** with `settings.damage_numbers` set, a floating Label3D appears at each
    hit position (0.6 s rise and fade).
  - Hearts get the right quarter fill proportions (fixing a Plan 1 follow-up).
- **Touch:** a pause button, top right, 64 px.

- [ ] **Step 1: Tests**
  - `test_quick_items.gd`:
    - `test_rice_cake_heals_4_and_decrements`
    - `test_empty_slot_noop`
    - `test_ward_salt_absorbs_next_hit`
  - `test_hero_kits.gd`:
    - `test_hud_objective_from_marker`
    - `test_damage_numbers_toggle`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: full HUD, quick items, compass and touch pause`

### Task 11: Settings and accessibility

**Interfaces:**
- **`save.settings` defaults:**

  | Key | Default |
  |---|---|
  | `music` | true |
  | `sfx` | true |
  | `cam_sens` | 1.0 (0.3–2.0) |
  | `cam_invert_y` | false |
  | `shake` | true |
  | `vibration` | true |
  | `damage_numbers` | false |
  | `subtitle_size` | "normal" (small / normal / large) |
  | `touch_auto_lock` | true |
  | `aim_assist` | true |
  | `difficulty` | "normal" (story / normal) |
  | `quality` | "" |
  | `bindings` | {} |

  - `Game.settings` is removed, and every read goes through `Game.save.settings`.
- **Settings panel:** grouped Camera, Combat, Display/Audio, Controls. Controls is the
  **remap** list for keyboard and gamepad:
  - Pressing a row waits for the next key or button (Esc cancels).
  - It writes `bindings[action] = {"key": keycode}` or `{"joy": button}` and applies it to
    InputMap at once and on boot.
  - "Reset to defaults" restores the `project.godot` bindings.
- **Effects:**
  - **Story difficulty:** damage taken ×0.5 through the Loadout, and enemy wind-ups ×1.25
    (`Enemy` reads `Game.save.settings`).
  - **Vibration:** `Input.vibrate_handheld(40)` when the hero is hurt, if enabled.
  - **Aim assist off:** disables Nene and Teks's 5° snap.
  - **Subtitle size:** scales `DialogueBox` text 0.85 / 1.0 / 1.25.
- **Hidden stats screen:** tapping the version label in Settings 5 times opens `StatsPanel`.
  It lists `level_stats` per level: attempts, clears, best time, deaths, heroes used, and
  extras found.

- [ ] **Step 1: Tests** in `test_save.gd` and `test_lobby3d.gd`:
  - `test_settings_defaults`
  - `test_binding_applies_to_inputmap`
  - `test_reset_bindings`
  - `test_story_slows_windup`
  - `test_version_tap_5_opens_stats`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: settings, accessibility and control remapping`

### Task 12: NPC dialogue, cleanup and smoke

- Rewrite `data/dialogue.json` with short original lines:
  - `intro`: Ermitanyo welcomes the three heroes to his fire (4–6 lines).
  - `pre_boss`: used by Plan 4.
  - `after_boss`.
  - `tao_greet`: Tao's first-visit line.
  - One line per quest for when it's given and claimed.
  - Portraits use `UiKit.portrait`.
- `tools/smoke.sh`:
  - Add `res://scenes/lobby3d.tscn|`. Keep the 9 level entries.
  - `main.tscn|` now boots the lobby.
- Update `docs/plan1-followups.md`: strike the touch pause and heart proportions, and add
  anything new.
- Update `README` / the in-game version label to `0.2.0-alpha.3`. Leave `export_presets.cfg`
  alone; Task 13 bumps it.
- [ ] **Commit** `chore: dialogue, smoke entries and cleanup for Plan 3`

### Task 13: Verification and alpha.3 release (controller; release only on the owner's word)

- [ ] `--import`, then GUT: everything passes, and there are no pending tests left.
- [ ] `tools/smoke.sh`: 11 entries, all ok.
- [ ] A desktop pass through the lobby: select a hero → START → map → dev-puzzles with Nene →
  chest → quit to lobby (gold kept) → buy an upgrade → resume flow. Take screenshots.
- [ ] On release: bump `export_presets.cfg` to `0.2.0-alpha.3` (code 4), push `habulan-3d`,
  tag `v0.2.0-alpha.3`, and confirm the APK is on Releases.
