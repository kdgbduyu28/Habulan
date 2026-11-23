# Habulan World 1 (run-and-gun) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the portrait isometric ARPG with a landscape 2D run-and-gun: the owner's campfire lobby + world map, 3 heroes, and World 1 (4 stages + the Aswang Queen boss stage), shipped to habulan.pages.dev and as APK v0.2.0.

**Architecture:** Pure rule classes in `scripts/core/` (RefCounted, GUT-tested) hold every number that decides an outcome: run lives/coins, settling rewards, stars, quests, shop. Scenes in `scripts/stage/` (2D physics) and `scripts/lobby/` read data from `data/*.json` and call those rule classes. The `Game` autoload owns the save and routes between lobby and stage. Hero and enemy art is cut from the owner's sheets by a Godot tool script into PNG parts and animated by a small cut-out rig.

**Tech Stack:** Godot 4.7.2, GDScript, Compatibility renderer, GUT (tests), Cloudflare Pages (web), GitHub Actions (APK).

**Spec:** `docs/superpowers/specs/2026-11-23-habulan-run-and-gun-design.md`

## Global Constraints

- Godot **4.7.2**, `gl_compatibility` on desktop and mobile; single-threaded web export.
- Display: base **1280×720**, `canvas_items` stretch, aspect `expand`; Android orientation **landscape** (`display/window/handheld/orientation=0`); desktop window override 960×540.
- **Owner's working rule:** while building, write code and tests but **do not run builds, tests, smoke runs or previews per task**. Every "run" step is batched into Task 15. Never claim anything works before Task 15.
- **No commits per task.** Commit/push/deploy only in Task 16, after the owner says go.
- No energy/stamina, ads, IAP, daily-login rewards, gacha or timers. Continue is paid with earned coins only.
- English UI with Filipino names. Font: Lilita One (`assets/fonts`). Third-party assets are CC0 (OFL for fonts) and listed in `CREDITS.md`.
- Web download under ~40 MB; web ≥30 fps on mid-range phones; APK 60 fps on the Redmi Turbo 3.
- Hero ids: `totoy`, `nene`, `teks`. Item slots: `weapon`, `armour`, `accessory`. Stage ids: `1-1` … `1-4` plus the boss stage `1-B` (5 nodes per world). No MP: skills use cooldowns, specials use charges.
- Physics layers: 1 `world`, 2 `hero`, 3 `enemy`, 4 `hero_shot`, 5 `enemy_shot`, 6 `pickup`.
- Input actions: `move_left`, `move_right`, `aim_up`, `crouch`, `jump`, `shoot`, `skill`, `special`, `pause`. Keys: arrows/WASD, J shoot, K jump, L skill, I special, Esc pause. Gamepad: left stick/d-pad, A jump, X shoot, B skill, Y special, Start pause.

## Review Focus

1. **Multi-touch:** holding Shoot while the left thumb steers and the right thumb taps Jump must keep all three held; a finger sliding off a button releases that button only. Test: Task 8 `test_touch_router.gd`.
2. **Falling into a gap** costs one life and respawns at the last checkpoint. It never falls forever, and it never costs two lives for one fall. Test: Task 11 `test_stage_gap.gd`.
3. **App sent to background / Back button mid-stage** opens the pause menu, and the stage doesn't keep running behind the phone's home screen. A killed app returns to the lobby with nothing stuck. Test: Task 11 `test_stage_gap.gd::test_focus_out_pauses`.
4. **An old ARPG save (version 1) or a corrupt save** starts a clean v2 game without crashing. A corrupt file is kept as `.bak`. Test: Task 2 `test_save.gd`.
5. **Wide phones (20:9, ~1600 px visible) in a lock arena narrower than the screen:** the camera centres the arena, and enemies spawn just off the visible edge, not inside it. Test: Task 8 `test_camera_math.gd`.

---

## File map

**Delete** (old game): `scripts/game/*` (except `audio.gd`, `display.gd`, `game.gd`, `main.gd`, which are rewritten), `scripts/game/skills/`, `scripts/game/enemy_brains/`, `scripts/ui/*` (except `ui_kit.gd`, `dialogue_box.gd`, which are adapted), `scripts/core/{readiness,targeting,run_ledger,story_runner}.gd`, `scenes/{overworld,dungeon,title}.tscn`, `scenes/debug/`, `assets/kaykit/`, `assets/shaders/`, `tools/{fetch_assets.sh,strip_glb_anims.py}` (fetch script re-pointed at audio only, if it covers audio; otherwise delete), `data/{classes,skills,dungeons,legendaries,npcs}.json`, `data/story/`, the old spec + plan in `docs/superpowers/`, `.superpowers/sdd/2026-11-20-*`, `tests/unit/test_story_runner.gd`.

**Keep/adapt:** `scripts/core/{save_game,roster,hero_state,stash,item,loot_roller,shop,xp_curve,cooldown,db,stat_block,hero_stats,combat_math}.gd`, `scripts/ui/ui_kit.gd`, `scripts/ui/dialogue_box.gd`, `scripts/game/{audio,display}.gd`, audio assets, fonts, `scripts/release.sh`, workflows, `.github/actions/setup-godot`, `tools/smoke.sh`, `tools/install_godot.sh`, `addons/gut`.

**Create:**
```
scripts/core/run_state.gd        in-stage lives/coins/continues/checkpoints/tallies
scripts/core/progress.gd         cleared stages, stars, secrets, unlocks
scripts/core/stage_result.gd     settles a RunState into the SaveGame
scripts/core/quests.gd           quest progress + claiming
scripts/core/tao.gd              Misteryosong Tao's stock + buying
scripts/core/stage_layout.gd     parsed stage JSON + geometry queries
scripts/core/touch_router.gd     touch index -> action mapping (pure)
scripts/core/camera_math.gd      forward-lock / arena framing math (pure)
scripts/game/game.gd             autoload (rewritten): save, routing, run
scripts/stage/stage.gd           builds a stage from StageLayout, runs it
scripts/stage/forward_camera.gd  Camera2D using CameraMath
scripts/stage/backdrop.gd        placeholder parallax silhouettes
scripts/stage/hero.gd            CharacterBody2D: move/jump/aim/hp
scripts/stage/hero_kit.gd        base kit (shoot/skill/special) + power-ups
scripts/stage/kits/{totoy,nene,teks}_kit.gd
scripts/stage/projectile.gd      Area2D shot (both teams)
scripts/stage/enemy.gd           base enemy (hp, contact, drops, hit flash)
scripts/stage/brains/{bat,crawler,flier,matriarch,queen}.gd
scripts/stage/spawner.gd         trigger spawns + arena waves
scripts/stage/pickup.gd          coin/food/special/power/crystal
scripts/stage/villager.gd        rescue target
scripts/stage/checkpoint.gd
scripts/stage/zone.gd            timed damage areas (Patintero Line, Spinning Defense)
scripts/stage/rig.gd             cut-out rig (Node2D) built from data/rigs.json
scripts/stage/rig_animator.gd    procedural idle/run/jump/shoot/hurt/die
scripts/stage/placeholder_art.gd _draw helpers: villager, pickups, crown, NPC portraits
scripts/ui/hud.gd                HP, lives, coins, special count, skill CD, boss bar
scripts/ui/touch_controls.gd     stick + 4 buttons, feeds TouchRouter -> Input
scripts/ui/pause_menu.gd, game_over_panel.gd, result_panel.gd
scripts/lobby/lobby.gd           campfire scene, hero seats + cards, side menu, Start Adventure
scripts/lobby/{world_map,inventory_panel,skills_panel,tao_panel,quests_panel}.gd
scripts/lobby/settings_panel.gd, stats_panel.gd, item_card.gd
scenes/main.tscn (kept), scenes/lobby.tscn, scenes/stage.tscn
data/heroes.json, worlds.json, stages/1-1..1-4.json, stages/1-B.json, enemies.json (rewritten),
data/item_bases.json, affixes.json (trimmed), shop.json, quests.json, dialogue.json, rigs.json
tools/cut_sprites.gd             headless sprite cutter
assets/sprites/<id>/<part>.png   generated by the cutter (committed)
docs/.gdignore                   keeps docs/concept out of the Godot import/export
tests/unit/test_{save,run_state,progress,stage_result,quests,tao,stage_layout,touch_router,camera_math}.gd
tests/integration/test_stage_gap.gd
```

---

### Task 1: Clean slate + landscape project

**Files:** deletions above; Modify `project.godot`, `export_presets.cfg`, `CREDITS.md`, `README.md`, `scripts/game/main.gd`, `scripts/game/display.gd`, `tools/smoke.sh`; Create `docs/.gdignore` (empty).

**Interfaces:** Produces: `main.gd` boots to `res://scenes/lobby.tscn` (or `res://scenes/stage.tscn` with user arg `--stage=<id>` for smoke/dev). `Display` keeps `profile()`, `setting(key)`, `apply_profile(name)`, and drops the portrait fitting. `setting("particles")` is new: `"low"` on web, `"high"` on desktop/APK.

- [ ] **Step 1:** Delete the files in the File map's Delete list.
- [ ] **Step 2:** `project.godot`: `config/version="0.2.0"`, `config/description="Chase the halimaws back into the dark — a Filipino-folklore run-and-gun."`, viewport 1280×720, window override 960×540, `handheld/orientation=0`. Replace `[input]` with the 9 actions from Global Constraints. Name physics layers 1–6 under `[layer_names]` (`2d_physics/layer_N`). Autoloads: `Display`, `Audio`, `Game`.
- [ ] **Step 3:** `export_presets.cfg`: Android `screen/orientation` set to landscape (or the 4.7 equivalent key the file uses). Web preset unchanged.
- [ ] **Step 4:** `CREDITS.md`: remove the KayKit rows; add "Hero and monster art: the owner's own (docs/concept)". README: a one-paragraph description of the new game plus the existing build/release section.
- [ ] **Step 5:** Test commands in `ci.yml`, `release.yml` and `release.sh` use `-gdir=res://tests/unit,res://tests/integration`.
- [ ] **Step 6:** `tools/smoke.sh` SCENES list becomes `res://scenes/lobby.tscn|` and `res://scenes/stage.tscn|--stage=1-1` … `--stage=1-4`.
- [ ] **Step 7:** Verify (no build): `grep -rn "kaykit\|overworld\|dungeon\|barbarian\|archer" scripts data scenes tests project.godot` returns nothing except comments you intend to keep.

### Task 2: Save model v2 (heroes, ranks, slots, wallet)

**Files:** Modify `scripts/core/{save_game,roster,hero_state,hero_stats,stat_block,db}.gd`; Create `data/heroes.json`, `data/worlds.json`, `scripts/core/progress.gd` (data only here; logic in Task 4); Test `tests/unit/test_save.gd`; rewrite `tests/unit/test_data.gd` and `test_progress.gd` for the new data.

**Interfaces:**
- `Roster.HERO_IDS := ["totoy", "nene", "teks"]` (rename from `CLASS_IDS`; keep `hero()`, `equip()`, `unequip()`, `wearer_of()`, `drop_missing()`).
- `HeroState`: `SLOTS := ["weapon", "armour", "accessory"]`, `ABILITIES := ["shoot", "skill", "special"]`, `var ranks := {"shoot": 1, "skill": 1, "special": 1}`, `func skill_points() -> int` (= `(level - 1) - Σ(rank - 1)`), `func rank_up(ability: String) -> bool` (false at `MAX_RANK` 5 or with no points). Remove `UNLOCK_LEVELS`, `skill_unlocked`, `skill_id`, story fields, `clears`.
- `HeroStats.compute(hero, stash) -> StatBlock` reads `Db.hero_def(id)` (`base`, `growth`). New: `static func power_rating(s: StatBlock) -> int` = `roundi(s.max_hp * 0.1 + s.power * 2.0 + s.defence * 0.5)`; `static func ability_mult(rank: int) -> float` = `1.0 + 0.1 * (rank - 1)`; `static func special_max(rank: int) -> int` = `3 + int(rank >= 3) + int(rank >= 5)`. Delete `legendaries()`.
- `SaveGame` `VERSION := 2`, fields: `roster`, `stash`, `coins := 0`, `crystals := 0`, `active_hero := "nene"`, `progress := Progress.new()`, `quests := {}`, `stage_stats := {}`, `bestiary := {}`, `settings := {"music": true, "sfx": true, "quality": ""}`, `seen := {}` (dialogue ids). `from_dict` with `version < 2` returns `SaveGame.new()`. `load_from` keeps the `.bak` behaviour and drops all RunLedger code.
- `Progress`: `var cleared := {}`, `var stars := {}` (stage → `[bool, bool, bool]`), `var secrets := {}`; `to_dict()` / `static from_dict(d)`.
- `Db`: add `heroes()`, `hero_def(id)`, `worlds()` (dict keyed `"1"`…`"6"`), `world(n: int)`, `stage(id)` (loads `data/stages/<id>.json`), `stage_ids(world: int) -> Array`; remove dungeon/class/skill/story/npc/legendary accessors.

`data/heroes.json` values (the spec leaves tuning to the builder; these are the starting numbers):

| id | name | base max_hp / power / defence / move_speed px/s | growth hp / power / defence |
|---|---|---|---|
| totoy | Totoy Patintero | 140 / 12 / 10 / 300 | 12 / 1.2 / 1.0 |
| nene | Nene Tirador | 90 / 10 / 0 / 330 | 7 / 1.1 / 0.3 |
| teks | Boy Teks & Trumpo | 110 / 11 / 5 / 310 | 9 / 1.1 / 0.6 |

Plus a per-hero `abilities` block holding the Task 9 numbers. `data/worlds.json`: worlds 1–6 with `name` and `boss` from the PDF table, `open` (only `"1"` true), and `stages`: 5 entries per world, `{"id": "<w>-<n>", "name": "..."}` for n = 1..4 plus `{"id": "<w>-B", "name": "<boss>", "boss": true}`, with the owner's names: W1 Forest Trail / Spooky Grove / Witch's Hut / Shadow Woods / Aswang; W2 Duwende Hills / Hidden Tunnels / Duwende Market / Underground City / Duwende King; W3 Mountain Path / Cliff Jump / Sky Bridge / Sacred Peak / Tikbalang; W4 Enchanted Trees / Smoke Forest / Fireflies Grove / Treehouse Ruins / Kapre; W5 Abandoned St. / Haunted Church / Cursed Mansion / Ghost Lake / White Lady; W6 Dark Fortress / Obsidian Bridge / Hellish Plains / Demon Castle / Hari ng Kadiliman. `Db.stage_ids(world)` returns the ids in that order; only World 1 has `data/stages/*.json` files.

- [ ] **Step 1: Write the failing tests** in `tests/unit/test_save.gd`:

```gdscript
extends GutTest

func test_round_trip() -> void:
	var s := SaveGame.new()
	s.coins = 120; s.crystals = 3; s.active_hero = "teks"
	s.roster.hero("teks").level = 4
	s.roster.hero("teks").ranks["skill"] = 3
	s.progress.cleared["1-1"] = true
	s.progress.stars["1-1"] = [true, false, true]
	var r := SaveGame.from_dict(s.to_dict())
	assert_eq(r.coins, 120); assert_eq(r.crystals, 3); assert_eq(r.active_hero, "teks")
	assert_eq(r.roster.hero("teks").ranks["skill"], 3)
	assert_eq(r.progress.stars["1-1"], [true, false, true])

func test_old_arpg_save_starts_fresh() -> void:
	var r := SaveGame.from_dict({"version": 1, "gold": 999, "active_hero": "barbarian"})
	assert_eq(r.coins, 0); assert_eq(r.active_hero, "nene")

func test_unknown_hero_falls_back() -> void:
	assert_eq(SaveGame.from_dict({"version": 2, "active_hero": "archer"}).active_hero, "nene")

func test_corrupt_file_backed_up() -> void:
	var p := "user://test_corrupt.json"
	var f := FileAccess.open(p, FileAccess.WRITE); f.store_string("{not json"); f.close()
	var s := SaveGame.load_from(p)
	assert_eq(s.coins, 0)
	assert_true(FileAccess.file_exists(p + ".bak"))

func test_skill_points() -> void:
	var h := HeroState.new("nene")
	assert_eq(h.skill_points(), 0)
	assert_false(h.rank_up("shoot"))
	h.level = 4
	assert_eq(h.skill_points(), 3)
	assert_true(h.rank_up("shoot")); assert_true(h.rank_up("shoot"))
	assert_eq(h.ranks["shoot"], 3); assert_eq(h.skill_points(), 1)

func test_rank_cap() -> void:
	var h := HeroState.new("nene"); h.level = 20
	for i in 4: h.rank_up("special")
	assert_false(h.rank_up("special"))
	assert_eq(h.ranks["special"], 5)

func test_power_and_special_max() -> void:
	assert_eq(HeroStats.special_max(1), 3); assert_eq(HeroStats.special_max(3), 4); assert_eq(HeroStats.special_max(5), 5)
	assert_almost_eq(HeroStats.ability_mult(3), 1.2, 0.0001)
	var s := StatBlock.new(); s.max_hp = 140; s.power = 12; s.defence = 10
	assert_eq(HeroStats.power_rating(s), 43)
```

- [ ] **Step 2:** Implement the interfaces above. Verify: batched (Task 15).

### Task 3: RunState (in-stage rules)

**Files:** Create `scripts/core/run_state.gd`; Test `tests/unit/test_run_state.gd`.

**Interfaces (produces):**
```gdscript
class_name RunState extends RefCounted
const START_LIVES := 3
const MAX_LIVES := 9
const COINS_PER_LIFE := 100
const CONTINUE_BASE := 50
var stage_id := ""; var hero_id := ""
var lives := START_LIVES
var coins := 0            # spendable this run
var coins_collected := 0  # never decreases; drives extra lives
var deaths := 0; var continues := 0
var checkpoint_x := 0.0
var villagers_freed := 0
var kills := {}           # enemy id -> int
var secrets_found: Array = []
var crystals := 0
var elapsed := 0.0
func _init(p_stage_id := "", p_hero_id := "") -> void
func add_coins(n: int) -> int          # returns lives gained (capped at MAX_LIVES)
func lose_life() -> bool               # deaths += 1; returns true when lives hit 0
func is_game_over() -> bool
func continue_cost() -> int            # CONTINUE_BASE * (continues + 1)
func can_continue(wallet: int) -> bool # coins + wallet >= cost
func pay_continue(wallet: int) -> int  # run coins first; returns amount owed from wallet; lives = START_LIVES; continues += 1
func reach_checkpoint(x: float) -> bool
func free_villager() -> void
func add_kill(enemy_id: String) -> void
func find_secret(id: String) -> bool   # false if already found this run
```

- [ ] **Step 1: Write the failing tests:**

```gdscript
extends GutTest

func test_extra_life_every_100() -> void:
	var r := RunState.new("1-1", "nene")
	assert_eq(r.add_coins(99), 0); assert_eq(r.lives, 3)
	assert_eq(r.add_coins(1), 1); assert_eq(r.lives, 4)
	assert_eq(r.add_coins(250), 2); assert_eq(r.lives, 6)

func test_lives_cap() -> void:
	var r := RunState.new(); r.lives = 9
	assert_eq(r.add_coins(100), 0); assert_eq(r.lives, 9)

func test_game_over_after_three() -> void:
	var r := RunState.new()
	assert_false(r.lose_life()); assert_false(r.lose_life()); assert_true(r.lose_life())
	assert_true(r.is_game_over()); assert_eq(r.deaths, 3)

func test_continue_costs_rise_and_use_run_coins_first() -> void:
	var r := RunState.new(); r.add_coins(30)
	for i in 3: r.lose_life()
	assert_eq(r.continue_cost(), 50)
	assert_false(r.can_continue(10)); assert_true(r.can_continue(20))
	assert_eq(r.pay_continue(100), 20)
	assert_eq(r.coins, 0); assert_eq(r.lives, 3); assert_eq(r.continues, 1)
	assert_eq(r.continue_cost(), 100)
	assert_eq(r.coins_collected, 30)

func test_spent_coins_do_not_reearn_lives() -> void:
	var r := RunState.new(); r.add_coins(90)
	for i in 3: r.lose_life()
	r.pay_continue(0)
	assert_eq(r.add_coins(10), 1)  # 100 collected total, despite 40 spent

func test_checkpoints_only_move_forward() -> void:
	var r := RunState.new()
	assert_true(r.reach_checkpoint(500)); assert_false(r.reach_checkpoint(400)); assert_true(r.reach_checkpoint(800))
	assert_eq(r.checkpoint_x, 800.0)

func test_secret_once() -> void:
	var r := RunState.new()
	assert_true(r.find_secret("1-3-a")); assert_false(r.find_secret("1-3-a"))
```

- [ ] **Step 2:** Implement. Verify: batched.

### Task 4: Progress, stage layout, settling a stage

**Files:** Modify `scripts/core/progress.gd`; Create `scripts/core/stage_layout.gd`, `scripts/core/stage_result.gd`, `data/stages/1-1.json` and `1-B.json` (minimal valid layouts for tests, keeping the Task 13 reward numbers; Task 13 replaces the geometry); Test `tests/unit/test_progress.gd`, `test_stage_layout.gd`, `test_stage_result.gd`.

**Stage JSON schema** (everything Tasks 8–13 read; world y grows downward, ground top usually 600):
```json
{
  "id": "1-1", "world": 1, "name": "Forest Edge", "difficulty": 1.0,
  "recommended_power": 25, "item_level": 1, "length": 6400, "end_x": 6300,
  "rewards": {"coins": 50, "xp": 80, "first_clear_crystals": 0},
  "ground": [[0, 1800, 600], [1960, 4000, 600]],
  "platforms": [[2300, 470, 220]],
  "checkpoints": [2000, 4200],
  "villagers": [[1500, 600], [3600, 470]],
  "pickups": [{"type": "coin", "x": 900, "y": 540}],
  "secrets": [{"id": "1-3-a", "x": 5200, "y": 300}],
  "spawns": [{"at": 700, "enemy": "bat", "count": 3, "from": "right", "interval": 0.4}],
  "arenas": [{"from": 3000, "to": 4100, "waves": [[{"enemy": "crawler", "count": 3, "from": "both"}]]}],
  "boss": "", "reward_room": false
}
```
`ground` = solid spans `[x0, x1, top_y]` (gaps between spans), `platforms` = one-way `[x, top_y, width]`, `from` ∈ `left|right|both|top|ground`, pickup `type` ∈ `coin|food|special|power_rapid|power_spread|power_heavy|crystal`, `boss` ∈ `""|aswang_matriarch|aswang_queen`.

**Interfaces (produces):**
- `StageLayout.from_dict(d: Dictionary) -> StageLayout`; fields mirror the JSON (`ground: Array[Vector3]` as (x0, x1, top), etc.); `const KILL_PLANE_Y := 900.0`; `func ground_top(x: float) -> float` (INF over a gap); `func villager_count() -> int`; `func respawn_point(checkpoint_x: float) -> Vector2` (`(checkpoint_x, top − 1)` when it is over ground; over a gap, the end of the nearest span before it minus 40).
- `Progress`: `func is_unlocked(stage_id: String) -> bool` (first stage of an open world: unlocked if world 1 or the previous world's last stage is cleared; otherwise the previous stage in `Db.stage_ids(world)` is cleared), `func star_count(stage_id) -> int`, `func world_stars(world: int) -> int`, `func merge_stars(stage_id, got: Array) -> int` (OR per star; returns newly earned count).
- `StageResult.settle(save: SaveGame, run: RunState, outcome: String, rng: RandomNumberGenerator) -> Dictionary` — `outcome` ∈ `clear|quit|fail`. Always records `stage_stats[stage] = {attempts, clears, deaths, clear_time_total, best_time, heroes: {id: n}}` and the bestiary (kills). Only `clear` pays: coins (`run.coins + rewards.coins`), XP (`rewards.xp + Σ kills × enemy.xp`) to `run.hero_id` via `XpCurve.add`, stars `[true, run.deaths == 0, run.villagers_freed >= layout.villager_count()]`, crystals (`run.crystals` + `first_clear_crystals` on first clear + 1 the first time a stage reaches 3 stars), the reward-room chest (`LootRoller.roll_chest`; a full stash converts it to coins at `Shop.sell_price`), `progress.cleared`, quest events (Task 6). Returns `{outcome, coins, xp, levels_gained, stars, new_stars, crystals, items, first_clear, quests_completed}`.

- [ ] **Step 1: Write the failing tests** (abridged; the names and assertions are the contract):
  - `test_stage_layout.gd`: `test_ground_top_over_gap` (`ground_top(1850) == INF`, `ground_top(100) == 600`), `test_respawn_point_snaps_to_ground` (`respawn_point(1000) == Vector2(1000, 599)`; over the gap `respawn_point(1900) == Vector2(1760, 599)`), `test_villager_count` (2).
  - `test_progress.gd`: `test_first_stage_unlocked`, `test_next_needs_previous_clear` (`1-2` false, then true after `cleared["1-1"]`), `test_locked_world` (`Db.world(2).open == false` → `is_unlocked("2-1")` false), `test_merge_stars_is_or` (`[true,false,true]` then `[true,true,false]` → stored `[true,true,true]`, second merge returns 1).
  - `test_stage_result.gd`, using `data/stages/1-1.json` and a seeded rng:
    - `test_clear_pays_coins_xp`: run with coins 40 and kills `{"bat": 5}`; after `settle(save, run, "clear", rng)`: `save.coins == 40 + 50`; `result.xp == 80 + 5 * Db.enemy("bat").xp`.
    - `test_quit_pays_nothing_but_records_attempt`: coins unchanged, `stage_stats["1-1"].attempts == 1`, `clears == 0`.
    - `test_stars_rules`: deaths 1 with both villagers freed → `[true, false, true]`.
    - `test_first_three_star_crystal_once`: the first perfect clear gives +1 crystal; the second perfect clear gives 0 from this rule.
    - `test_first_clear_flag`.
    - `test_full_stash_chest_becomes_coins`: clearing `1-B` (a `reward_room` stage) with the stash filled to `Stash.CAPACITY`.
- [ ] **Step 2:** Implement. Verify: batched.

### Task 5: Items, loot and Tao's shop

**Files:** Modify `scripts/core/{item,loot_roller,shop,stash}.gd`, rewrite `data/item_bases.json`, trim `data/affixes.json`; Create `scripts/core/tao.gd`, `data/shop.json`; Test `tests/unit/test_tao.gd`, update `test_loot.gd`.

**Interfaces:**
- Remove legendary support (`Item.legendary_id`, `legendary_text`, `LootRoller._pick_legendary`, `data/legendaries.json`). Rarity 0–3 stays (Common/Rare/Epic/Legendary = stat tiers only).
- `LootRoller.make_item(base_id: String, rarity: int, item_level: int) -> Item` (rolls `AFFIX_COUNT[rarity]` affixes) and `LootRoller.roll_chest(stage: Dictionary, hero_id: String) -> Item` (chest rarity weights; base allowed for `hero_id`; `item_level` from the stage). `roll_item` loses its dungeon arg, or is deleted if nothing uses it.
- Affixes kept: `power, max_hp, defence, crit_chance, crit_mult, attack_speed, move_speed, cdr, gold_find`.
- Item bases: weapons `goma_tsinelas` (totoy), `bayabas_tirador` (nene), `lumang_teks` (teks); armour `kamiseta` (max_hp), `kapote` (max_hp + defence); accessories `anting_anting` (crit_chance), `pulseras` (attack_speed), `salakot` (move_speed). Display names are those words, capitalised.
- `Tao.stock(save: SaveGame) -> Array` (entries whose `world` ≤ the highest open-and-unlocked world), `Tao.can_buy(save, entry_id) -> bool`, `Tao.buy(save, entry_id, rng) -> Item` (null if unaffordable or the stash is full; deducts `coins` or `crystals` per `currency`; stock is unlimited). `Shop.sell(save, uid)` stays and pays `coins`. Drop the potion-slot code.
- `data/shop.json` World 1 entries: one Common of each weapon at 120 coins; Rare `kamiseta`/`kapote`/`anting_anting`/`pulseras`/`salakot` at 300 coins; one Epic per weapon at 15 crystals.

- [ ] **Step 1: Write the failing tests:** `test_buy_with_coins` (coins 120 → buying the common tsinelas leaves 0 and the stash holds 1 item with rarity 0), `test_cannot_afford`, `test_crystal_currency` (an epic costs crystals only and leaves coins alone), `test_full_stash_refuses_and_keeps_money`, `test_stock_hides_locked_worlds` (a fake entry with `"world": 2` is absent), `test_chest_item_fits_hero` (`roll_chest(stage, "nene")` weapon ⇒ `can_equip("nene")`).
- [ ] **Step 2:** Implement. Verify: batched.

### Task 6: Quests and dialogue data

**Files:** Create `scripts/core/quests.gd`, `data/quests.json`, `data/dialogue.json`; Modify `scripts/core/stage_result.gd` (emit events); Test `tests/unit/test_quests.gd`.

**Interfaces:**
- Quest def: `{"id", "kind": "main|side", "title", "text", "requires": "<id>"?, "goal": {...}, "reward": {"coins"?, "crystals"?, "xp"?, "item_rarity"?}}`. Goal types: `clear_stage{stage}`, `clear_with_hero{stage, hero}`, `free_villagers{count}`, `kill{enemy, count}`, `stage_stars{stage, stars}`, `world_stars{world, stars}`.
- `save.quests[id] = {"progress": int, "done": bool, "claimed": bool}`.
- `Quests.record(save: SaveGame, event: Dictionary) -> Array` (ids newly done). Events: `{"type": "clear", "stage", "hero"}`, `{"type": "kills", "enemy", "count"}`, `{"type": "villagers", "count"}`. Star goals are re-evaluated from `save.progress` on every record. A quest whose `requires` isn't claimed makes no progress.
- `Quests.visible(save) -> Array` (claimable first, then in progress; mains before sides; hidden while `requires` is unclaimed). `Quests.claim(save, id, rng) -> Dictionary` (pays the reward; XP goes to `save.active_hero`; `item_rarity` uses `LootRoller.roll_chest` with stage 1-B's `item_level`).
- World 1 quests: mains `m1`–`m5` = clear 1-1, 1-2, 1-3, 1-4, 1-B (`m2` requires `m1`, …), rewards 50/60/80/100 coins, + 1 crystal for `m3`, 3 crystals for `m5`. Sides: `s_villagers` free 10 → 100 coins; `s_bats` kill 50 bats → 60 coins; `s_totoy` clear 1-1 with totoy, `s_nene` 1-2 with nene, `s_teks` 1-3 with teks → 80 XP each; `s_star_13` 3 stars on 1-3 → 2 crystals; `s_world1` 15 stars in world 1 → an Epic item.
- `data/dialogue.json`: `intro` (shown once on first lobby visit), `pre_boss` (first time 1-B is started), `after_boss` (first clear of 1-B), and a short line on each main quest. Ermitanyo speaks. Bestiary text lives in `data/enemies.json` (`lore`, `weakness`). Write all the copy now.

- [ ] **Step 1: Write the failing tests:** `test_clear_completes_main` (`m1` done after a clear of 1-1), `test_requires_blocks_progress` (clearing 1-2 before `m1` is claimed leaves `m2` not done), `test_kill_counter_accumulates` (two events of 30 bats → `s_bats` done once, returned once), `test_claim_pays_once` (a second claim returns `{}` and pays nothing), `test_world_stars_from_progress`.
- [ ] **Step 2:** Implement. `StageResult.settle` calls `Quests.record` for the clear, the kills and the villagers, and returns the ids in `quests_completed`. Verify: batched.

### Task 7: Sprite cutter and cut-out rig

**Files:** Create `tools/cut_sprites.gd`, `data/rigs.json`, `assets/sprites/**`, `scripts/stage/rig.gd`, `scripts/stage/rig_animator.gd`.

**Interfaces:**
- `godot --headless -s tools/cut_sprites.gd -- <sheet.webp> <rig_id>…` reads `data/rigs.json` and, for each part, crops `rect` from its `sheet`. It makes near-white pixels connected to the crop border transparent (flood fill, tolerance 24/255 per channel, so the black outlines stop the fill), optionally mirrors the part so every rig faces **right**, and writes `assets/sprites/<rig_id>/<part>.png`.
- `rigs.json` per id (`totoy`, `nene`, `teks`, `bat`, `aswang_crawler`, `aswang_flier`): `{"sheet": "heroes|monsters", "flip": bool, "scale": float, "parts": [{"name", "rect": [x,y,w,h], "pivot": [x,y], "parent": "", "pos": [x,y], "z": int}], "muzzle": [x,y], "foot_y": float}`. The heroes come from the small side-view turnaround figures, the bat from the bat silhouette, the crawler from the crouched pose, and the flier from the winged pose on the monster sheet. Measure the rects by viewing the sheets. **Minimum rig = one `body` part**. Split out `head`, `arm` (aims and recoils), `leg_front`/`leg_back` and `wings` where the drawing allows. Patch a hidden join by overlapping parts rather than painting.
- `Rig.build(rig_id: String) -> Rig` (Node2D; `part(name) -> Sprite2D` or null; `muzzle_global() -> Vector2`; `set_facing(dir: int)`; `tint(c: Color)`). `RigAnimator` (child node): `play(state: String)` with states `idle, run, jump, fall, shoot, crouch, hurt, die, swoop`. Motion is procedural (sine bob, leg swing, squash/stretch, arm recoil, a white flash on hurt, fall + fade on die) and uses only the parts that exist. Gameplay talks to the rig only through these calls, so frame-by-frame sheets can replace it later.
- [ ] **Step 1:** Measure the rects, write `rigs.json`, write the cutter.
- [ ] **Step 2:** Write `rig.gd` and `rig_animator.gd`. Verify (batched): run the cutter, look at every PNG for leftover white halos, and check the rigs in Task 15.

### Task 8: Stage shell — Game routing, layout building, camera, controls, hero movement

**Files:** Rewrite `scripts/game/game.gd`; Create `scenes/stage.tscn`, `scripts/stage/{stage,forward_camera,backdrop,hero,placeholder_art}.gd`, `scripts/core/{camera_math,touch_router}.gd`, `scripts/ui/touch_controls.gd`; Test `tests/unit/test_camera_math.gd`, `test_touch_router.gd`.

**Interfaces:**
- `Game` (autoload): `var save: SaveGame`, `var run: RunState` (null outside a stage), `func start_stage(stage_id: String) -> void` (refuses a locked stage; `run = RunState.new(id, save.active_hero)`; changes scene to `stage.tscn`), `func finish_stage(outcome: String) -> Dictionary` (calls `StageResult.settle`, persists, clears `run`), `func go_lobby()`, `func persist()`, `func stats(hero_id := "") -> StatBlock`, `func set_active_hero(id)`, `func pay_continue() -> bool`.
- `Stage.setup(layout: StageLayout, run: RunState) -> void` (used by tests). In `_ready` it calls `setup(StageLayout.from_dict(Db.stage(Game.run.stage_id)), Game.run)`. It builds `StaticBody2D` ground per span and one-way platforms (`one_way_collision`), each drawn as flat polygons; `Backdrop` (3 parallax layers of silhouette hills/trees plus a moon in purple/green tones from the PDF); the hero at x 120; the end marker at `end_x`.
- `CameraMath.forward_left(prev_left: float, hero_x: float, view_w: float, lead := 0.4) -> float` (= `max(prev_left, hero_x - view_w * lead)`), `CameraMath.arena_bounds(from: float, to: float, view_w: float) -> Vector2` (`(from, to)` when wide enough, else centred `(c - view_w/2, c + view_w/2)`), `CameraMath.spawn_x(side: String, left: float, view_w: float) -> float` (`left - 40` or `left + view_w + 40`).
- `ForwardCamera`: uses `get_viewport_rect().size.x` as `view_w`; `lock_arena(from, to)` / `unlock()`. The left edge is a wall: the hero is clamped to `x ≥ left + 24`.
- `TouchRouter.new(buttons: Dictionary)` (`action → Rect2`): `press(index: int, pos: Vector2) -> String`, `move(index, pos) -> String` (returns the action released when the finger leaves its rect, else `""`), `release(index) -> String`, `held() -> Array`. `static func stick_actions(v: Vector2) -> Array` (`x < -0.35` move_left, `x > 0.35` move_right, `y < -0.5` aim_up, `y > 0.5` crouch).
- `TouchControls` (CanvasLayer): the stick floats where the left-half touch starts (radius 90), plus buttons Shoot, Jump, Skill and Special (each at least 96 px, bottom-right cluster). It calls `Input.action_press/release`. Shown when `DisplayServer.is_touchscreen_available()`.
- `Hero` (CharacterBody2D): gravity 2200, jump velocity −820, coyote 0.1 s, jump buffer 0.12 s, a 50% jump cut on early release, drop-through one-way platforms with crouch+jump, move speed from stats, `aim: Vector2` (forward; up while `aim_up`; down while airborne + `crouch`), `facing`. HP from `Game.stats()`. `func take_hit(amount: float, from_x: float) -> void` (mitigate by defence; ignored while invulnerable; 1.0 s invulnerability after a hit, 2.0 s after respawn; knockback). Signals `died`, `hp_changed(hp, max_hp)`.

- [ ] **Step 1: Write the failing tests.**
  - `test_camera_math.gd`:
    - `assert_eq(CameraMath.forward_left(500, 400, 1280), 500.0)` (never back)
    - `assert_eq(CameraMath.forward_left(0, 1000, 1280), 488.0)`
    - `assert_eq(CameraMath.arena_bounds(3000, 4100, 1600), Vector2(2750, 4350))` (wide phone, narrow arena)
    - `assert_eq(CameraMath.arena_bounds(3000, 4400, 1280), Vector2(3000, 4400))`
    - `assert_eq(CameraMath.spawn_x("right", 2750, 1600), 4390.0)`
  - `test_touch_router.gd`:
    - `test_three_fingers_held`: press 0 on shoot, 1 on jump → `held()` has both; release 1 → only shoot.
    - `test_slide_off_releases_only_that_button`: `move(0, far)` returns `"shoot"`; another finger's jump is still held.
    - `test_stick_actions`: `Vector2(-0.8, -0.7)` → `["move_left", "aim_up"]`, `Vector2(0.2, 0.1)` → `[]`.
- [ ] **Step 2:** Implement. Verify: batched.

### Task 9: Hero kits, projectiles, power-ups

**Files:** Create `scripts/stage/{hero_kit,projectile,zone}.gd`, `scripts/stage/kits/{totoy,nene,teks}_kit.gd`; Modify `data/heroes.json` (`abilities`).

**Interfaces:**
- `Projectile.spawn(parent: Node, at: Vector2, dir: Vector2, spec: Dictionary, team: String) -> Projectile`. Spec keys: `damage, speed, gravity, lifetime, pierce (-1 = infinite), homing (rad/s), bounce (bool, bounces off ground), radius, tag_bonus {tag: mult}, texture_id`. Team `hero` hits layer 3, team `enemy` hits layer 2. `func blocked()` (shields destroy enemy shots).
- `HeroKit` (Node, child of Hero): `func shoot(aim: Vector2)` respects the fire interval; `func skill()` uses `Cooldown.effective(base, ranks.skill, stats.cdr)`; `func special()` needs `specials_left > 0`; `specials_left` starts at `HeroStats.special_max(ranks.special)` and refills from pickups up to the max. `func apply_power(kind: String)` sets `power_kind` and `power_shots`. Damage per hit = `CombatMath.roll_hit(stats.power, mult * HeroStats.ability_mult(rank), 0, crit_chance, crit_mult, rng).amount`. Signals `special_changed(n)`, `cooldown_changed(left, total)`.
- Numbers (`data/heroes.json` → `abilities`):
  - **totoy:** shoot tsinelas `mult 1.6, interval 0.45, speed 700, gravity 900, lifetime 0.6, pierce 1`. Skill Shield Bash `cd 5, dash 260 px in 0.25 s, mult 2.5, knockback 500, block 0.8 s` (frontal: blocks enemy shots and contact). Special Patintero Line: a `Zone` 320 px wide around him for 5 s; enemies inside take `mult 0.8` every 0.25 s and are pushed out; he takes 50% damage inside.
  - **nene:** shoot marbles `mult 0.55, interval 0.12, speed 1300, lifetime 0.9`. Skill Scatter `cd 4, 5 marbles ±20°, mult 0.9`. Special Garlic Shot `mult 6.0, speed 1500, pierce -1, tag_bonus {aswang: 2.0}`.
  - **teks:** shoot teks cards `mult 0.8, interval 0.22, speed 900, homing 3.0, lifetime 1.1`. Skill Spinning Defense `cd 9, 4 s, 3 tops orbiting r 70, mult 0.6 per touch, per-target 0.3 s`, blocks shots. Special Trumpo Storm: 6 bouncing tops across the visible ground for 3 s, `mult 1.2`, per-target 0.3 s.
  - **Power-ups:** `power_rapid` (interval ×0.5, 40 shots), `power_spread` (3-way ±12°, 30 shots), `power_heavy` (mult ×2, radius ×1.5, 25 shots).
- Projectile looks: tsinelas/marble/card/top/garlic drawn by `PlaceholderArt` unless a PNG exists in `assets/sprites/fx/`. The ability icons on the sheet are lobby/HUD icons: cut them in Task 7's cutter as `icons/<hero>_<ability>.png`.
- [ ] **Step 1:** Implement. Verify: batched (Task 15 play-test: each hero distinct within 30 s).

### Task 10: Enemies, spawner, arenas

**Files:** Create `scripts/stage/{enemy,spawner}.gd`, `scripts/stage/brains/{bat,crawler,flier,matriarch}.gd`; Rewrite `data/enemies.json`.

**Interfaces:**
- `data/enemies.json`: `bat {hp 12, contact 8, speed 220, xp 2, coin_chance 0.2, rig "bat"}`, `crawler {hp 30, contact 12, speed 180, lunge_range 260, lunge_speed 420, lunge_cd 2.0, xp 4, coin_chance 0.4, rig "aswang_crawler"}`, `flier {hp 40, contact 14, hover_height 180, swoop_every 3.0, telegraph 0.5, xp 6, coin_chance 0.5, rig "aswang_flier"}`, `aswang_matriarch {hp 600, contact 20, xp 60, rig "aswang_crawler", scale 1.8, tint "#c9a0ff", summon_every 6.0, spit 3}`, `aswang_queen` (Task 12). Each has `name`, `lore` and `weakness` text, plus `tags: ["aswang"]` (every World 1 enemy, bats included, is aswang kin, so the Garlic Shot bonus applies).
- `Enemy` (CharacterBody2D or Node2D for fliers): `func setup(id: String, difficulty: float)` (hp and contact × difficulty), `func hit(amount: int, tags_bonus: Dictionary)` (flash, death → `Game.run.add_kill(id)`, coin drop by `coin_chance`), signal `died(enemy)`. A brain is a child Node with `func tick(enemy, hero, delta)`.
- `Spawner`: trigger spawns fire once when the camera's right edge passes `at`. Arenas lock the camera when the hero passes `from + 200`, run their waves in order (the next wave starts when the current one is dead), then unlock and show "GO →". Spawn positions come from `CameraMath.spawn_x`. `top` drops from y −60; `ground` rises at a random x inside the view. Max 20 alive; extras queue.
- [ ] **Step 1:** Implement. Verify: batched.

### Task 11: Stage loop — pickups, villagers, checkpoints, death, game over, pause, HUD, result

**Files:** Create `scripts/stage/{pickup,villager,checkpoint}.gd`, `scripts/ui/{hud,pause_menu,game_over_panel,result_panel}.gd`; Modify `scripts/stage/stage.gd`; Test `tests/integration/test_stage_gap.gd`.

**Interfaces/behaviour:**
- Pickups: coin `+1` (`run.add_coins`; a life gain shows a "1UP" pop), food `+30% max HP`, special `+1`, power-ups → `kit.apply_power`, crystal `run.crystals += 1` (secret crystals only spawn if `save.progress.secrets` lacks the id; picking one calls `run.find_secret` and settle stores it).
- Villager: tied figure; shooting or touching it frees it once → `run.free_villager()`, drops a coin burst (5) plus 30% chance of a power-up.
- Checkpoint: a lantern that lights when passed → `run.reach_checkpoint(x)`.
- Death (HP 0 or `y > StageLayout.KILL_PLANE_Y`): `run.lose_life()` exactly once per death. If not game over, respawn at `layout.respawn_point(run.checkpoint_x)` with full HP, and the camera's forward-left is reset to frame the respawn. A death inside a locked arena restarts that arena's current wave. If game over: `GameOverPanel` shows Continue (cost from `run.continue_cost()`, disabled unless `run.can_continue(save.coins)`) and Restart (new RunState, reload) and Quit.
- Reaching `end_x` (or the boss dying, then the reward room's chest opening) → `Game.finish_stage("clear")` → `ResultPanel` (stars animate in, coins/XP/crystals/items, level-ups, quests completed) → Continue → lobby.
- Pause: the `pause` action, `NOTIFICATION_APPLICATION_FOCUS_OUT` and `NOTIFICATION_WM_GO_BACK_REQUEST` all open `PauseMenu` (`get_tree().paused = true`): Resume, Restart, Quit to lobby (`finish_stage("quit")`).
- HUD (top-left: hero chip, HP bar, lives; top-centre: coins and a crystal if any; top-right: pause button; above the right buttons: the Special count on the Special button, a cooldown sweep on the Skill button; boss bar at the bottom while a boss is alive).
- `run.elapsed` advances only while unpaused.
- Audio: `Audio.sfx(name)` drops its Vector3 position arg; map shot, hit, enemy death, coin, pickup, 1UP, checkpoint, villager freed, hurt, death, boss roar and UI clicks to the existing SFX files. Music: lobby uses the village loop, stages the cave loop. Particles and backdrop detail follow `Display.setting("particles")` (`low` on web).

- [ ] **Step 1: Write the failing integration test** `tests/integration/test_stage_gap.gd`:

```gdscript
extends GutTest

func _layout() -> StageLayout:
	return StageLayout.from_dict({"id": "t", "world": 1, "name": "t", "difficulty": 1.0,
		"recommended_power": 1, "item_level": 1, "length": 3000, "end_x": 2900,
		"rewards": {"coins": 0, "xp": 0, "first_clear_crystals": 0},
		"ground": [[0, 600, 600], [900, 3000, 600]], "platforms": [], "checkpoints": [300],
		"villagers": [], "pickups": [], "secrets": [], "spawns": [], "arenas": [],
		"boss": "", "reward_room": false})

func test_gap_costs_one_life_and_respawns() -> void:
	var stage = load("res://scenes/stage.tscn").instantiate()
	var run := RunState.new("t", "nene")
	stage.auto_setup = false
	add_child_autofree(stage)
	stage.setup(_layout(), run)
	run.reach_checkpoint(300)
	stage.hero.global_position = Vector2(750, 400)  # over the gap
	await wait_physics_frames(150)
	assert_eq(run.lives, 2)
	assert_eq(run.deaths, 1)
	assert_lt(stage.hero.global_position.x, 600.0)
	assert_lt(stage.hero.global_position.y, 601.0)

func test_focus_out_pauses() -> void:
	var stage = load("res://scenes/stage.tscn").instantiate()
	stage.auto_setup = false
	add_child_autofree(stage)
	stage.setup(_layout(), RunState.new("t", "nene"))
	stage.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(get_tree().paused)
	get_tree().paused = false
```
(`Stage.auto_setup := true` is the flag that makes `_ready` read `Game.run`; tests turn it off.)

- [ ] **Step 2:** Implement. Verify: batched.

### Task 12: Aswang Matriarch (elite) and Aswang Queen (boss)

**Files:** Create `scripts/stage/brains/queen.gd` (the matriarch brain is from Task 10); Modify `data/enemies.json`, `scripts/stage/stage.gd` (boss intro, reward room).

**Behaviour:**
- **Matriarch** (1-3, arena at the end): lunges like a crawler, spits a 3-shot fan every 4 s (telegraph flash 0.4 s), summons 3 bats every 6 s (max 6 bats alive).
- **Queen** (1-B): `hp 1800, contact 22, xp 250`, flier rig ×2.4, tint `#b070ff`, crown from `PlaceholderArt`. The arena locks at the boss, the name banner shows "ASWANG QUEEN", and the boss bar appears.
  - **Phase 1** (>50% HP): hovers at the top third; screen-crossing dive along a telegraphed line (0.7 s); a 5-shot spit fan; summons 4 bats every 8 s.
  - **At 50%:** a 1.2 s invulnerable roar while the tint shifts red, then **Phase 2**: everything 25% faster, adds Shriek (a ground shockwave ring travelling outward from her landing point that the hero must jump), and summons 2 crawlers instead of bats.
  - **On death:** enemies clear, coins burst, then the reward room opens: the camera unlocks, a short run right, a chest. Opening the chest → `finish_stage("clear")`.
- `pre_boss` dialogue plays before the first 1-B fight; `after_boss` plays in the lobby after the first clear (tracked in `save.seen`).
- [ ] **Step 1:** Implement. Verify: batched (Task 15 play-test: beatable with a level-3 hero in starting gear).

### Task 13: World 1 stage layouts

**Files:** Write `data/stages/1-1.json` … `1-4.json` and `1-B.json` (replacing Task 4's minimal 1-1 and 1-B); Modify `tools/smoke.sh` (add `--stage=1-B`).

Shape per the spec table; target 3–5 min each at a normal pace (~250–300 px/s of travel plus fights); the boss stage is shorter:

| | name | length | difficulty | rec. power | rewards coins/xp/first-clear crystals | villagers | checkpoints | must include |
|---|---|---|---|---|---|---|---|---|
| 1-1 | Forest Trail | ~7000 | 1.0 | 25 | 50 / 80 / 0 | 2 | 2 | flat start, one small gap, first bats, aim-up moment (bats above), 1 arena (crawlers), a power-up |
| 1-2 | Spooky Grove | ~8500 | 1.15 | 35 | 60 / 100 / 0 | 3 | 3 | two-sided ambush arena, canopy drops (`top`), platforms over 3 gaps, fliers |
| 1-3 | Witch's Hut | ~8500 | 1.3 | 45 | 80 / 130 / 2 | 3 | 3 | a hidden route (high platforms off-screen-up reached from a platform chain) with coins + crystal secret `1-3-a`; Matriarch arena at the end (`boss: aswang_matriarch`) |
| 1-4 | Shadow Woods | ~9000 | 1.4 | 50 | 100 / 160 / 0 | 3 | 3 | the hardest regular stage: long mixed waves of all four World 1 enemy types, two arenas, darker backdrop tint |
| 1-B | Aswang | ~3500 | 1.5 | 55 | 150 / 250 / 5 | 0 | 1 | short run-up with one mixed wave, then the Queen (`boss: aswang_queen`, `reward_room: true`) |

Coins per stage should total ≥100 in 1-2, 1-3 and 1-4 so an extra life is reachable. 1-1 and 1-4 also have a secret each (`1-1-a`, `1-4-a`) for a first-time crystal.
- [ ] **Step 1:** Write the five files. Verify: `test_stage_layout.gd` gains `test_all_world1_layouts_parse` (every `Db.stage_ids(1)` parses, `end_x < length`, every checkpoint and villager x is over ground or a platform). Run batched.

### Task 14: Lobby (owner's campfire mock-up), world map, app icon

**Files:** Create `scenes/lobby.tscn`, `scripts/lobby/{lobby,world_map,inventory_panel,skills_panel,tao_panel,quests_panel,settings_panel,stats_panel,item_card}.gd`; Adapt `scripts/ui/{ui_kit,dialogue_box}.gd`; Modify `data/rigs.json` + `tools/cut_sprites.gd` inputs (lobby art, stage thumbnails, icon), `project.godot` (`config/icon`), `export_presets.cfg` (Android launcher icons, web icon/PWA).

**Lobby layout (1280×720; wide screens add side space; matches the owner's mock-up):**
```
┌ HABULAN logo ───────────────────────────────── 🪙 coins 💎 crystals ┐
│                         ▼ P1                          ┌ Inventory ┐ │
│   Totoy (seated)    Nene (seated, glow)   Teks (seated)│ Skills    │ │
│                 🔥 campfire                           │ Upgrade   │ │
│ ┌ red card ────┐ ┌ gold card ───┐ ┌ purple card ─┐   │ Quests  • │ │
│ │face Lv HP pow│ │face Lv HP pow│ │face Lv HP pow│   │ Settings  │ │
│ │role, 1 line  │ │role, 1 line  │ │role, 1 line  │   │ Exit Game │ │
│ └──────────────┘ └──────────────┘ └──────────────┘   └───────────┘ │
│                                                  [ START ADVENTURE ▶ ] │
└────────────────────────────────────────────────────────────────────┘
```
- **Background:** placeholder moonlit forest clearing (`Backdrop`-style silhouettes, moon, lantern glow, a campfire with flickering light/particles per `Display.setting("particles")`).
- **Heroes:** the large poses from `heroes.webp` cut by the cutter (white-bg flood fill) as `assets/sprites/lobby/<hero>.png`, placed around the fire, with an idle breathing bob. The selected hero (= `save.active_hero`) glows (shader-free: a soft additive halo sprite) and gets a bouncing **P1** marker; tapping a hero or card calls `Game.set_active_hero`.
- **Hero cards:** frame colour Totoy `#c0392b`, Nene `#e0a52a`, Teks `#7b3fc4`; face crop from the sheet's expression row (`assets/sprites/faces/<hero>.png`); name (Totoy Patintero, Nene Tirador, Boy Teks & Trumpo), `Lv. N`, role, HP bar (`stats.max_hp`), power (`HeroStats.power_rating`), one-line description (`data/heroes.json` `blurb`). No MP.
- **Right menu** opens modal panels over the scene: **Inventory** (`inventory_panel`: the active hero's 3 slots, bag filtered by slot + `can_equip`, equip/unequip, `item_card` with rarity colour, stats, sell), **Skills** (`skills_panel`: the 3 abilities with their icons, rank pips, "+" while `skill_points() > 0`), **Upgrade** (`tao_panel`: Misteryosong Tao placeholder portrait + flavour line, stock grid with coin/crystal prices, Buy disabled when unaffordable or bag full), **Quests** (`quests_panel`: Ermitanyo portrait, `Quests.visible` with Claim, Bestiary sub-tab: met enemies' name/lore/weakness, unmet "???"; red dot on the menu button when claimable), **Settings** (music, SFX, quality Auto/Low/High, version label; 5 taps → `stats_panel` with per-stage attempts, clears, avg/best time, deaths, hero counts), **Exit Game** (`get_tree().quit()`; hidden when `OS.has_feature("web")`).
- **START ADVENTURE** → `world_map`.
- **World map** (`world_map.gd`, full screen, scrollable on narrow screens): 6 world panels in a 2-column grid like the owner's mock (header with world number + name + icon; 4 stage cards + 1 boss card). A card shows its picture, `id` and name, and stars (★ per `progress.stars`) when cleared; locked cards are dimmed with a lock; worlds 2–6 are greyed with "Coming soon". Tapping an unlocked card opens a stage panel: name, recommended power vs. your power (green ≥, amber <), active hero face, **PLAY** → `Game.start_stage(id)`. Back returns to the campfire.
- **Owner's image files (optional inputs):** if `docs/concept/worlds.*` exists, cut its 30 card pictures (picture area only, no label strip) into `assets/sprites/stages/<id>.png` and use them on the cards; otherwise draw flat cards in each world's colours. If `docs/concept/icon.*` exists, crop it inside its rounded border to a square, write `icon.png` (1024) for `config/icon`, the Android launcher icons (main 192 + adaptive foreground 432 on the icon's own dark background colour) and the web favicon/PWA icons (144/180/512); otherwise keep `icon.svg`. Both crops go through the cutter (a `crop`-only mode without flood fill).
- **First visit:** the `intro` dialogue. After the first 1-B clear: `after_boss`.
- [ ] **Step 1:** Implement. Verify: batched (Task 15 preview pass).

### Task 15: Verification pass (run when the owner asks, before any deploy)

- [ ] **Step 1:** Order matters: cutter → `--import` → GUT → smoke. `./tools/install_godot.sh` if needed, then the cutter over both sheets: `"$GODOT" --headless -s tools/cut_sprites.gd -- docs/concept/heroes.webp docs/concept/monsters.webp`. Expected: PNGs under `assets/sprites/*`, no white halo when viewed on a dark background. The cutter writes new PNGs and the project's `.godot` class/import cache is stale until re-imported, so always run Step 2's `--import` after it.
- [ ] **Step 2:** Re-import (after the cutter, and after any script/class_name change), then unit + integration tests: `"$GODOT" --headless --path . --import; "$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit,res://tests/integration -gexit`. Expected: all pass, 0 errors.
- [ ] **Step 3:** `./tools/smoke.sh` (it runs `--import` itself first, and fails on engine `ERROR:` lines too). Expected: every scene runs 600 frames with no script errors.
- [ ] **Step 4:** `./scripts/release.sh --no-deploy`, then serve `build/web` through the preview tools and play: lobby → 1-1 with each hero → 1-2 → 1-3 (find the secret) → 1-4 → 1-B (beat the Queen) → result → Tao buy → equip → Ermitanyo claim. Check touch controls at 375×812 rotated (812×375) and at a 20:9 width. Record timings in `docs/playtest.md`.
- [ ] **Step 5:** Fix what broke, re-running the failing step until clean.

### Task 16: Ship (owner said: replace the web app and APK)

- [ ] **Step 1:** Ask the owner to confirm commit + push + deploy. Then commit everything (including the earlier CI work) in logical commits, and push.
- [ ] **Step 2:** `./scripts/release.sh` → habulan.pages.dev. Expected: the deploy URL prints and the new game loads.
- [ ] **Step 3:** `./scripts/release.sh --apk` → tag `v0.2.0`; GitHub Actions builds the APK into Releases.
- [ ] **Step 4:** Portfolio (`personal/portfolio`): update the Habulan page's description, tech and screenshot to the run-and-gun; build and deploy the same way as before.
- [ ] **Step 5:** Update the `habulan-app` memory and the README.
