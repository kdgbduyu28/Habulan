# Habulan First Playable Slice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build Habulan's first playable slice. That's the portrait isometric overworld with 6 entrances
(dungeons 1–2 open, 3–6 sealed), all 3 heroes with their stories through dungeon 2, auto-attack +
tap-skill combat, persistent loot/stash/shop, saving, and Android APK + web builds.

**Architecture:** A Godot 4.7.2 project at the repo root using the Compatibility renderer. Game
rules live in pure `RefCounted` scripts under `scripts/core/` with no scene dependencies, unit-tested
with GUT. Content (classes, skills, enemies, dungeons, items, affixes, story) lives in JSON under
`data/`, loaded by `Db`. Scenes are thin: rooms, the overworld and most UI are built in code from
that data, so adding a class, dungeon or gun later means editing data plus assets.

**Tech Stack:** Godot 4.7.2-stable (GDScript, gl_compatibility), GUT 9.x, KayKit CC0 packs
(Adventurers, Skeletons, Dungeon Remastered, Medieval Hexagon), Kenney CC0 audio + font,
GitHub Actions (APK), Cloudflare Pages via wrangler (web).

**Spec:** `docs/superpowers/specs/2026-11-20-habulan-design.md`

## Global Constraints

- Repo root: `/Users/timothymaerskborja/Developer/personal/habulan`, remote `git@github.com:kdgbduyu28/Habulan.git` (public).
- Godot **4.7.2-stable**, renderer `gl_compatibility` on all platforms; web export **single-threaded** (`variant/thread_support=false`).
- Portrait only: base viewport **720×1280**, stretch `canvas_items`, aspect `expand`; Android orientation `portrait`.
- Performance: up to ~20 enemies on screen; APK 60 fps on a Redmi Turbo 3; web ≥30 fps on mid-range phone browsers with the `low` quality profile; web download **< 40 MB**.
- Every asset is CC0 and listed in `CREDITS.md` (pack name, author, URL, licence).
- Level cap **20**. Stash **60** slots. **3** potion slots at start. Dodge: **0.4 s** invulnerability, **2 s** cooldown. Skills unlock at levels **1, 3, 6**.
- Rarity affix counts: Common 0, Rare 1, Epic 2, Legendary 3 + 1 legendary effect. ~12 affixes, 6 legendary effects (2 per class).
- Readiness: green = hero level ≥ recommended; yellow = 1–2 under; red = 3+ under. Entering is never blocked by readiness.
- Death: return to the entrance, keep XP and gold, lose gear picked up this run. Retreat (pause menu, or the app closing/backgrounding mid-dungeon): keep everything.
- Boss clear: a guaranteed Rare-or-better drop for the hero's class; first clear per hero also gives a bonus chest.
- Story scenes are 2–5 lines, always skippable, data-driven (`data/story/<class>.json`). English UI with Filipino names.
- No energy, daily rewards, ads, IAP, gambling or loot boxes.
- **Owner's working style:** while tasks are in progress, write code and tests but **do not run** Godot, tests, exports or previews. Tests run at the two checkpoints (Task 9 performance spike — **ask the owner first** — and Task 14). **No commits** until the owner says so (Task 14 lists the commit).

## Review Focus

1. **Stash full when a run ends.** Items that don't fit are auto-sold for gold and the result screen says so; nothing vanishes silently. → `test_resolve_overflow_items_are_sold` in Task 4.
2. **App killed or backgrounded mid-dungeon.** The active run is persisted, and on the next launch it is resolved as a retreat (loot kept, hero on the overworld at that entrance). → `test_load_resolves_active_run_as_retreat` in Task 4.
3. **Missing, corrupt or older-version save file.** Never a crash: missing → new game; corrupt → copy to `save.json.bak` and start a new game; old version → migrated. → `test_corrupt_save_backs_up_and_starts_new`, `test_v0_save_migrates` in Task 4.
4. **Equip conflicts in the shared stash.** Wrong class/slot is rejected. An armour/amulet already worn by another hero moves to the new hero (the old hero's slot empties). Selling an equipped item is refused. → `test_equip_moves_shared_item_between_heroes`, `test_cannot_sell_equipped` in Tasks 3–4.
5. **Death and boss kill in the same frame / double end-of-run.** `RunLedger.resolve` runs once; a second call is ignored, and a boss that died first means a clear. → `test_resolve_is_idempotent` in Task 4.

---

## File structure

```
project.godot  export_presets.cfg  icon.svg  .gitignore  README.md  CREDITS.md
addons/gut/                       vendored GUT
assets/kaykit/characters/         Barbarian.glb Mage.glb Rogue_Hooded.glb Rogue.glb Knight.glb
                                  Skeleton_Minion.glb Skeleton_Rogue.glb Skeleton_Warrior.glb Skeleton_Mage.glb
assets/kaykit/dungeon/            floor/wall/door/torch/chest/barrel/pillar/stairs subset (+ textures)
assets/kaykit/nature/             trees, rocks, hills, mountain, bridge, home, market, well, church, flags
assets/kaykit/weapons/            crossbow_2handed, staff, axe_1handed, arrow
assets/audio/{sfx,music}/  assets/fonts/  assets/ui/
assets/shaders/tint.gdshader      albedo × tint colour (recolouring monsters/NPCs)
assets/shaders/telegraph.gdshader red pulsing disc for boss wind-ups
data/classes.json skills.json enemies.json dungeons.json item_bases.json affixes.json legendaries.json npcs.json
data/story/barbarian.json mage.json archer.json
scripts/core/      pure logic, class_name, no Node deps (tested)
  db.gd xp_curve.gd combat_math.gd stat_block.gd hero_stats.gd item.gd loot_roller.gd
  stash.gd hero_state.gd roster.gd readiness.gd cooldown.gd targeting.gd run_ledger.gd
  save_game.gd shop.gd story_runner.gd
scripts/game/      game.gd (autoload "Game"), display.gd (autoload "Display"), iso_camera.gd,
  hero.gd, hero_anim.gd, skills/*.gd, projectile.gd, area_effect.gd, enemy.gd, enemy_brains/*.gd,
  boss.gd, loot_drop.gd, room_builder.gd, dungeon.gd, overworld.gd, dungeon_entrance.gd, npc.gd, audio.gd
scripts/ui/        hud.gd joystick.gd skill_button.gd inspect_card.gd dialogue_box.gd pause_menu.gd
  result_screen.gd stash_screen.gd shop_screen.gd settings_screen.gd title_screen.gd toast.gd
scenes/            main.tscn title.tscn overworld.tscn dungeon.tscn hero.tscn enemy.tscn debug/perf_spike.tscn
tests/unit/        test_*.gd
tools/fetch_assets.sh  tools/install_godot.sh
scripts/release.sh .github/workflows/release.yml web/shell.html
```

---

### Task 1: Toolchain and project skeleton

**Files:**
- Create: `tools/install_godot.sh`, `project.godot`, `.gitignore`, `README.md`, `icon.svg`, `addons/gut/` (vendored), `scenes/main.tscn`, `scripts/game/display.gd`

**Interfaces:**
- Produces: autoload `Display` with `func profile() -> String` (`"high"`/`"low"`) and `func apply_profile(name: String) -> void`; autoload slot `Game` reserved for Task 4's `scripts/game/game.gd`.

- [ ] **Step 1: Write `tools/install_godot.sh`.** It downloads `Godot_v4.7.2-stable_macos.universal.zip` to `/Applications/Godot.app`, and `Godot_v4.7.2-stable_export_templates.tpz`, extracting **only** `templates/android_*`, `templates/web_nothreads_*` and `templates/version.txt` into `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`, then deleting the .tpz. It's idempotent (skips if present). It prints the free disk space before and after.
- [ ] **Step 2: Run it.** Installing is allowed (it isn't a build). Expected: `/Applications/Godot.app` exists and the templates directory lists the android and web_nothreads zips. Total < 1 GB on disk.
- [ ] **Step 3: Write `project.godot`.** Name `Habulan`; main scene `res://scenes/main.tscn`; `rendering/renderer/rendering_method="gl_compatibility"` (and `.mobile`); viewport 720×1280, `window/stretch/mode="canvas_items"`, `aspect="expand"`; `display/window/handheld/orientation=1` (portrait); input actions `move_left/right/up/down` (WASD + arrows), `skill_1/2/3` (1/2/3), `dodge` (Space), `potion` (Q), `interact` (E), `pause` (Esc); autoloads `Display`, `Game`. Physics layers: 1 world, 2 hero, 3 enemy, 4 hero_projectile, 5 enemy_projectile, 6 pickup, 7 trigger.
- [ ] **Step 4: Vendor GUT.** Use the latest GUT 9.x release from github.com/bitwes/Gut into `addons/gut/`, and enable the plugin in `project.godot`.
- [ ] **Step 5: Write `scripts/game/display.gd`.** Profiles: `high` = directional shadows on, max 8 torch OmniLights, MSAA 2×, `scaling_3d_scale` 1.0; `low` = no shadows, max 3 OmniLights, no MSAA, scale 0.75. Default `low` when `OS.has_feature("web")`, else `high`; a saved setting overrides it (read in Task 4). On web, when the window is wider than 9:16, set `get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP` so desktop shows a centred phone-shaped column; re-check on `size_changed`.
- [ ] **Step 6: Write `.gitignore`** (`.godot/`, `build/`, `*.tmp`, `export_credentials.cfg`, `.DS_Store`), `README.md` (what it is, how to open in Godot 4.7.2, how to run tests, release commands, link to spec), a simple original `icon.svg` (Habulan wordmark-free silhouette of a running figure on a dark-red disc), and a minimal `scenes/main.tscn` (a `Node` whose script switches to the title scene in Task 12).
- [ ] **Step 7: `git init`, add remote `origin`.** No commit yet (owner's rule).

### Task 2: Assets and credits

**Files:**
- Create: `tools/fetch_assets.sh`, `assets/**`, `assets/shaders/tint.gdshader`, `assets/shaders/telegraph.gdshader`, `CREDITS.md`

- [ ] **Step 1: Write `tools/fetch_assets.sh`.** It downloads from `https://raw.githubusercontent.com/KayKit-Game-Assets/<repo>/main/<path>` (repos: `KayKit-Character-Pack-Adventures-1.0`, `KayKit-Character-Pack-Skeletons-1.0`, `KayKit-Dungeon-Remastered-1.0`, `KayKit-Medieval-Hexagon-Pack-1.0`) only the files listed in the file structure above, plus their textures and each pack's `LICENSE.txt`. It also gets Kenney CC0 packs (RPG Audio, Impact Sounds, Interface Sounds, Kenney Fonts) from kenney.nl and two CC0 music loops (overworld, dungeon) from OpenGameArt; confirm the CC0 licence on each page before using it. The script writes into a temp dir and copies the chosen files into `assets/`. Keep `assets/` under **25 MB** so the web build stays under 40 MB.
- [ ] **Step 2: Run it** and check: `du -sh assets` < 25 MB; every `.glb`/`.gltf` opened by later tasks exists.
- [ ] **Step 3: Write `tint.gdshader`** (spatial; `uniform sampler2D albedo_tex`, `uniform vec4 tint : source_color = vec4(1)`, `uniform float emission_boost = 0.0`; ALBEDO = tex.rgb × tint.rgb) and `telegraph.gdshader` (unshaded, transparent red disc whose alpha pulses with `fill` 0→1 over the wind-up).
- [ ] **Step 4: Write `CREDITS.md`** with every pack: name, author (Kay Lousberg / Kenney / OpenGameArt author), source URL and licence.

### Task 3: Core rules — data, stats, XP, combat math, items, loot

**Files:**
- Create: `data/classes.json`, `skills.json`, `enemies.json`, `dungeons.json`, `item_bases.json`, `affixes.json`, `legendaries.json`; `scripts/core/db.gd`, `xp_curve.gd`, `combat_math.gd`, `stat_block.gd`, `item.gd`, `loot_roller.gd`, `stash.gd`, `cooldown.gd`, `targeting.gd`, `readiness.gd`
- Test: `tests/unit/test_data.gd`, `test_xp_curve.gd`, `test_combat_math.gd`, `test_loot.gd`, `test_stash.gd`, `test_cooldown.gd`, `test_readiness.gd`, `test_targeting.gd`

**Interfaces (Produces):**
- `class_name Db` — static, caches on first call: `classes() -> Dictionary`, `skills()`, `enemies()`, `dungeons()`, `item_bases()`, `affixes()`, `legendaries()`, `npcs()`, `story(class_id: String) -> Dictionary`, `dungeon(id: String) -> Dictionary`, `static func load_json(path: String) -> Variant`. Each returns a dict keyed by id.
- `class_name XpCurve` — `const LEVEL_CAP := 20`; `static func xp_to_next(level: int) -> int` = `50 + 50 * level`; `static func add(level: int, xp: int, gained: int) -> Vector2i` (x = new level, y = leftover xp; at cap, xp stays 0).
- `class_name CombatMath` — `static func mitigate(raw: float, defence: float) -> float` = `raw * 100.0 / (100.0 + defence)`; `static func roll_hit(power: float, multiplier: float, defence: float, crit_chance: float, crit_mult: float, rng: RandomNumberGenerator) -> Dictionary` → `{amount: int (≥1), crit: bool}`.
- `class_name StatBlock` (RefCounted) — float fields `max_hp, power, defence, crit_chance, crit_mult, attack_speed, move_speed, cdr, lifesteal, hp_regen, potion_heal, gold_find`; `func add_affix(id: String, value: float) -> void`.
- `class_name Item` (RefCounted) — `enum Rarity { COMMON, RARE, EPIC, LEGENDARY }`; fields `uid: String, base_id: String, rarity: int, item_level: int, affixes: Array` (of `{id, value}`), `legendary_id: String`; `func slot() -> String` (`"weapon"|"armour"|"amulet"`), `func allowed_classes() -> Array`, `func base_power() -> float` = base `power` × `(1 + 0.12 × (item_level − 1))`, `func display_name() -> String`, `func to_dict() -> Dictionary`, `static func from_dict(d: Dictionary) -> Item`.
- `class_name LootRoller` — `func _init(rng: RandomNumberGenerator)`; `func roll_rarity(source: String, max_rarity: int) -> int`; `func roll_item(source: String, dungeon: Dictionary, class_id: String, uid: String = "") -> Item` (may return `null`; empty `uid` → generated); `func roll_gold(dungeon: Dictionary, source: String) -> int`. `source` ∈ `"normal" | "elite" | "boss" | "chest" | "ambient"`.
- `class_name Stash` — `const CAPACITY := 60`; `func add(item: Item) -> bool`, `func take(uid: String) -> Item`, `func get_item(uid: String) -> Item`, `func items() -> Array`, `func is_full() -> bool`, `func free_slots() -> int`, `to_dict()/from_dict()`.
- `class_name Cooldown` — `static func effective(base: float, rank: int, cdr: float) -> float` = `base × (1 − 0.05 × (rank − 1)) × (1 − min(cdr, 0.4))`.
- `class_name Targeting` — `static func nearest_index(origin: Vector3, points: Array, max_range: float) -> int` (−1 if none within range; ties → lowest index).
- `class_name Readiness` — `enum { GREEN, YELLOW, RED }`; `static func of(hero_level: int, recommended: int) -> int`.

**Data values (pinned here so tests and content agree):**
- `classes.json`: `barbarian` (model `Barbarian.glb`, weapon type `axe`, attack `melee_arc` range 2.2 m, arc 120°, interval 0.9 s, ×1.0, anim `1H_Melee_Attack_Chop`; base hp 140 / power 12 / def 10; growth hp 14 / power 1.6 / def 1.2; move 4.5), `mage` (`Mage.glb`, `staff`, `projectile` range 9 m, interval 1.0 s, anim `Spellcast_Shoot`; base 90/14/5; growth 9/2.0/0.6; move 4.6), `archer` (`Rogue_Hooded.glb`, `crossbow`, `projectile` range 11 m, interval 0.8 s, anim `2H_Ranged_Shoot`; base 105/13/7; growth 11/1.8/0.9; move 4.8). Each lists `skills` [3 ids], `dodge_anim` `Dodge_Forward`, `death_anim` `Death_A`, crit base 5% / ×1.5.
- `skills.json` (9): `trumpo_whirlwind` (Lv1, cd 7, radius 3, 4 ticks × 0.6, anim `2H_Melee_Attack_Spinning`), `leap_slam` (Lv3, cd 10, leap ≤7 m, radius 2.5, ×2.2, stun 1.2 s), `sigaw` (Lv6, cd 18, +30% power 6 s, anim `Cheer`), `kidlat` (Lv1, cd 6, ×1.4, 3 bounces, bounce range 5), `orasyon_shield` (Lv3, cd 14, absorbs 40% max hp for 6 s), `apoy_nova` (Lv6, cd 12, radius 5, ×2.0), `volley` (Lv1, cd 6, 5 bolts, 50° fan, ×0.8 each), `bitag` (Lv3, cd 12, trap root 2.5 s, ×1.2, lasts 10 s), `ulan_ng_pana` (Lv6, cd 14, radius 3.5 at the target, 6 ticks × 0.5). Each has `max_rank_bonus` text + numbers (e.g. whirlwind radius +1).
- `enemies.json`: `duwende` (Skeleton_Minion, scale 0.6, tint #8fbf5a, hp 18, power 4, speed 3.2, brain `swarm`, xp 6), `tiyanak` (Skeleton_Rogue, 0.55, #e8d9c4, hp 26, power 7, speed 4.0, brain `ambush`, xp 10), `aswang` (Skeleton_Warrior, 0.95, #5b2333, hp 40, power 9, speed 5.2, brain `chaser`, xp 14); bosses `duwende_king` (Skeleton_Minion, 1.6, #d4af37, hp 420, brain `boss_duwende_king`, xp 90) and `giant_tiyanak` (Skeleton_Rogue, 1.8, #f0e6dc, hp 760, brain `boss_giant_tiyanak`, xp 160). Elites: ×3 hp, ×1.3 scale, ×2.5 xp. Stub entries (with `"slice": false`) for tikbalang, manananggal, kapre, aswang_lord.
- `dungeons.json`: 6 entries with `name, recommended_level, overworld_pos [x,z], max_rarity, gold [min,max], sealed, boss, rooms[]`. D1 `punso_ng_duwende` rec 1, pos [0,-25], max_rarity 2 (Epic), 3 rooms + boss; D2 `kweba_sa_sapa` rec 4, pos [24,-62], max_rarity 3, 4 rooms + boss, room 2 has a `side_room` per class id; D3 `balete_grove` rec 7 [-30,-100], D4 `lumang_simbahan` rec 10 [20,-140], D5 `puno_ng_kapre` rec 13 [-24,-175], D6 `pintuan_ng_impyerno` rec 16 [0,-205], all `sealed: true`. A room is `{size: [w,h] in 4 m tiles, waves: [[{enemy, count, elite?}]], decor: [...]}`. **Spawn counts are tuned so that killing everything in D1 takes a level-1 hero to exactly level 4, and D2 takes a level-4 hero to exactly level 7** (XP: 450 and 900 respectively, at enemy XP × the hero-level-independent values above).
- `item_bases.json`: weapons `bolo`, `itak` (axe; barbarian), `tungkod`, `baston_ng_babaylan` (staff; mage), `pana_kahoy`, `pana_bakal` (crossbow; archer); armour `damit_tela`, `katad`, `baluti` (any class; base defence); amulets `anting_anting`, `agimat` (any class; base hp).
- `affixes.json` (12): `max_hp, power, defence, crit_chance, crit_mult, attack_speed, move_speed, cdr, lifesteal, hp_regen, potion_heal, gold_find`, each `{min, max, per_level}`, rolled as `lerp(min, max, rng) + per_level × item_level`.
- `legendaries.json` (6): `whirlwind_fire_trail`, `slam_aftershock` (barbarian); `kidlat_extra_chains` (+2 bounces), `nova_echo` (casts twice) (mage); `volley_pierce`, `bitag_explodes` (archer). Each `{class, skill, label}`.
- Loot tables (in `loot_roller.gd` as consts): gear drop chance normal 0.12 / elite 0.5 / boss 1.0 / chest 1.0 / ambient 0.0; rarity weights normal [70,25,5,0], elite [30,50,17,3], boss [0,60,30,10] (never Common), chest [0,50,40,10]; result clamped to the dungeon's `max_rarity`; boss/chest items always for the hero's class weapon or a shared slot. Item level = recommended level + `rng.randi_range(0, 2)`.

- [ ] **Step 1: Write the data files** with the values above.
- [ ] **Step 2: Write the tests** (don't run them yet):

```gdscript
# test_data.gd
func test_every_class_skill_exists(): for c in Db.classes().values(): for s in c.skills: assert_true(Db.skills().has(s))
func test_every_dungeon_enemy_exists(): # every wave entry and boss id is in enemies.json
func test_dungeon1_full_clear_levels_1_to_4():
    var v = XpCurve.add(1, 0, _dungeon_xp("punso_ng_duwende")); assert_eq(v.x, 4)
func test_dungeon2_full_clear_levels_4_to_7():
    var v = XpCurve.add(4, 0, _dungeon_xp("kweba_sa_sapa")); assert_eq(v.x, 7)
func test_only_d1_d2_unsealed(): # sealed flags are [false,false,true,true,true,true]
# test_xp_curve.gd
func test_xp_to_next(): assert_eq(XpCurve.xp_to_next(1), 100); assert_eq(XpCurve.xp_to_next(19), 1000)
func test_add_multi_level(): assert_eq(XpCurve.add(1, 0, 450), Vector2i(4, 0))
func test_cap(): assert_eq(XpCurve.add(20, 0, 99999), Vector2i(20, 0))
# test_combat_math.gd
func test_mitigate(): assert_almost_eq(CombatMath.mitigate(100, 100), 50.0, 0.001)
func test_min_damage_one(): assert_eq(CombatMath.roll_hit(0.1, 1, 999, 0, 1.5, rng).amount, 1)
func test_crit_always(): var h = CombatMath.roll_hit(10, 1, 0, 1.0, 1.5, rng); assert_true(h.crit); assert_eq(h.amount, 15)
# test_loot.gd  (seeded rng, 2000 rolls)
func test_boss_never_common()
func test_rarity_clamped_to_max_rarity()     # D1 never yields LEGENDARY
func test_affix_counts_by_rarity()           # 0/1/2/3, no duplicate affix ids on one item
func test_legendary_has_effect_for_class()   # legendary_id's class == hero class when weapon
func test_ambient_never_drops_gear()
func test_item_roundtrip_dict()              # Item.from_dict(i.to_dict()) equals i field by field
# test_stash.gd
func test_capacity_60()                      # 61st add returns false
func test_take_removes()
# test_cooldown.gd
func test_rank1_no_cdr(): assert_almost_eq(Cooldown.effective(10, 1, 0), 10.0, 0.001)
func test_cdr_capped(): assert_almost_eq(Cooldown.effective(10, 1, 0.9), 6.0, 0.001)
# test_readiness.gd
func test_bands(): assert_eq(Readiness.of(5,4), Readiness.GREEN); assert_eq(Readiness.of(3,4), Readiness.YELLOW); assert_eq(Readiness.of(2,4), Readiness.YELLOW); assert_eq(Readiness.of(1,4), Readiness.RED)
# test_targeting.gd
func test_nearest_in_range()                 # picks closest within range; -1 when all beyond
```

- [ ] **Step 3: Implement the scripts** with the signatures above. A generated `Item.uid` is `str(Time.get_unix_time_from_system()) + "-" + str(randi())`; tests pass explicit uids.

### Task 4: Heroes, roster, save game, run resolution, shop

**Files:**
- Create: `scripts/core/hero_state.gd`, `roster.gd`, `hero_stats.gd`, `run_ledger.gd`, `save_game.gd`, `shop.gd`, `scripts/game/game.gd`
- Test: `tests/unit/test_roster.gd`, `test_save_game.gd`, `test_run_ledger.gd`, `test_shop.gd`, `test_hero_stats.gd`

**Interfaces:**
- Consumes: `Item`, `Stash`, `XpCurve`, `StatBlock`, `Db` (Task 3).
- Produces:
  - `class_name HeroState` — `class_id: String, level: int = 1, xp: int = 0, equipped: Dictionary = {weapon:"", armour:"", amulet:""}, story_seen: Dictionary, story_flags: Dictionary, clears: Dictionary` (`dungeon_id → {best_time: float, count: int}`); `func skill_unlocked(i: int) -> bool` (levels 1/3/6); `func skill_rank(i: int) -> int` = `clamp(1 + (level − unlock_level) / 3, 1, 5)` (integer division; 0 if locked); `to_dict()/from_dict()`.
  - `class_name Roster` — `heroes: Dictionary` (`"barbarian"|"mage"|"archer"` → HeroState, all created at level 1); `func equip(class_id: String, uid: String, stash: Stash) -> bool` (rejects a wrong slot or class; if another hero wears it, unequip from them first); `func unequip(class_id: String, slot: String) -> void`; `func wearer_of(uid: String) -> String` ("" if none).
  - `class_name HeroStats` — `static func compute(hero: HeroState, stash: Stash) -> StatBlock` (class base + growth × (level − 1) + equipped base power/defence/hp + affixes).
  - `class_name RunLedger` — `func _init(class_id: String, dungeon_id: String)`; fields `xp: int, gold: int, items: Array[Item], elapsed: float, resolved: bool`; `func resolve(outcome: String, save: SaveGame) -> Dictionary` with `outcome` ∈ `"clear"|"retreat"|"death"`; returns `{xp, gold, kept: Array[Item], lost: Array[Item], auto_sold: Array[Item], auto_sold_gold: int, level_ups: int, first_clear: bool}`; the second call returns `{}`. XP is applied for every outcome; items are moved to the stash for clear/retreat (overflow → auto-sold at `Shop.sell_price`); death drops the items; clear records `clears` (best time, count).
  - `class_name SaveGame` — `const VERSION := 1`; fields `roster: Roster, stash: Stash, gold: int, potion_slots: int = 3, potions: int = 3, bestiary: Dictionary` (enemy id → true when met), `bosses_beaten: Dictionary, settings: Dictionary` (`music: bool, sfx: bool, quality: String`), `active_hero: String = "barbarian"`, `last_entrance: String`, `active_run: Dictionary` (a serialised RunLedger or {}); `to_dict()`, `static func from_dict(d: Dictionary) -> SaveGame` (runs `_migrate` from any `version < VERSION`; v0 = a dict without `version` and with a `heroes` key at the top level), `static func load_from(path: String) -> SaveGame` (missing → new; unparsable → copy to `path + ".bak"`, new; `active_run` non-empty → resolve as `"retreat"` then clear it), `func save_to(path: String) -> Error` (write `path + ".tmp"`, then `DirAccess.rename_absolute`).
  - `class_name Shop` — `const POTION_PRICE := 0` (refills at the well are free), `const MAX_POTION_SLOTS := 6`; `static func sell_price(item: Item) -> int` = `(5 + 2 × item_level) × [1, 3, 8, 20][rarity]`; `static func sell(save: SaveGame, uid: String) -> int` (returns gold gained, 0 and no change if equipped); `static func slot_upgrade_price(slots: int) -> int` = `200 × (slots − 2)`; `static func buy_potion_slot(save: SaveGame) -> bool`.
  - Autoload `Game` (`scripts/game/game.gd`) — `const SAVE_PATH := "user://save.json"`; `var save: SaveGame`; `var run: RunLedger`; signals `gold_changed(int)`, `run_ended(Dictionary)`; `func begin_run(dungeon_id: String, class_id: String) -> void` (sets `save.active_run`, persists, changes to `scenes/dungeon.tscn`); `func end_run(outcome: String) -> Dictionary`; `func persist() -> void`; handles `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_WM_CLOSE_REQUEST` by syncing `run` into `save.active_run` and persisting. Loads in `_ready` and applies `settings.quality` via `Display.apply_profile`.

- [ ] **Step 1: Write the tests** (no running):

```gdscript
# test_roster.gd
func test_all_three_heroes_start_level_1()
func test_equip_rejects_wrong_class()           # bolo on mage → false, slot unchanged
func test_equip_moves_shared_item_between_heroes()  # armour on barbarian, then archer equips it → barbarian.equipped.armour == ""
func test_skill_rank(): # level 1 → rank(0)=1, rank(1)=0 (locked); level 13 → rank(0)=5, rank(2)=3
# test_run_ledger.gd
func test_resolve_death_keeps_xp_and_gold_drops_items()
func test_resolve_retreat_keeps_items()
func test_resolve_clear_records_best_time_and_first_clear()
func test_resolve_overflow_items_are_sold()     # stash with 59 items, ledger with 3 → 1 kept, 2 auto_sold, gold += their sell price
func test_resolve_is_idempotent()               # second resolve returns {} and changes nothing
# test_save_game.gd  (use "user://test_save.json")
func test_roundtrip()                           # every field equal after save_to/load_from
func test_missing_file_starts_new()
func test_corrupt_save_backs_up_and_starts_new()  # write "{not json" → new game, .bak contains the bad text
func test_v0_save_migrates()                    # {"heroes": {...}, "gold": 50} → version 1, gold 50, heroes kept
func test_load_resolves_active_run_as_retreat() # saved active_run with 2 items → items in stash, active_run == {}
# test_shop.gd
func test_sell_price(): # rare item level 4 → (5+8)*3 = 39
func test_cannot_sell_equipped()
func test_potion_slot_upgrade_caps_at_6()
# test_hero_stats.gd
func test_level_growth_and_gear()               # barbarian lv 3 + armour def 5 → defence 10 + 2*1.2 + 5
```

- [ ] **Step 2: Implement the core scripts and `game.gd`** with the signatures above.

### Task 5: Story data and runner

**Files:**
- Create: `scripts/core/story_runner.gd`, `data/story/barbarian.json`, `mage.json`, `archer.json`, `data/npcs.json`
- Test: `tests/unit/test_story_runner.gd`

**Interfaces:**
- Produces: `class_name StoryRunner` — `static func scene_for(story: Dictionary, hero: HeroState, trigger: String) -> Dictionary` returns the first scene whose `trigger` matches, whose `requires` flags are all set on the hero, and which hasn't been seen; or `{}`. `static func mark_seen(hero: HeroState, scene: Dictionary) -> void` (marks it seen and applies its `sets` flags). Triggers: `arrive_barrio`, `talk:<npc_id>`, `enter:<dungeon_id>`, `side_room:<dungeon_id>`, `boss_defeated:<dungeon_id>`.
- Scene shape: `{id, trigger, requires: [], sets: [], lines: [{speaker, portrait, text}]}` (2–5 lines).
- `npcs.json`: `aling_nena` (sari-sari store owner; model `Rogue.glb`, tint #c98b5a), `lolo_kanor` (village elder at the well; `Knight.glb`, tint #9c9c9c).

- [ ] **Step 1: Write tests:** `test_returns_unseen_matching_scene`, `test_skips_seen`, `test_requires_flags`, `test_mark_seen_sets_flags`, `test_every_scene_has_2_to_5_lines` (over all three story files), `test_each_hero_covers_slice_triggers` (every hero has `arrive_barrio`, `talk:aling_nena`, `talk:lolo_kanor`, `enter:` and `boss_defeated:` for both open dungeons, and `side_room:kweba_sa_sapa`).
- [ ] **Step 2: Write the three stories** from the spec's premises: the Barbarian (a former bantay hunting the aswang that took their village), the Mage (a babaylan apprentice chasing a stolen anting-anting), the Archer (a hunter marked by a tikbalang). Each covers the arrival, both NPCs, entering D1, the D1 boss, entering D2, the D2 side room, and the D2 boss, ending on a hook toward the sealed north ("the old seals are breaking"). Tone: warm, folksy, a little spooky. Original writing.
- [ ] **Step 3: Implement `story_runner.gd`.**

### Task 6: Hero, camera, input

**Files:**
- Create: `scripts/game/iso_camera.gd`, `hero.gd`, `hero_anim.gd`, `scenes/hero.tscn`, `scripts/ui/joystick.gd`, `skill_button.gd`, `hud.gd`

**Interfaces:**
- Consumes: `HeroStats`, `Cooldown`, `Targeting`, `CombatMath`, `Game.save`, `Db.classes()`.
- Produces:
  - `IsoCamera` (Camera3D rig) — `@export var target: Node3D`; yaw 45°, pitch −55°, distance 18 m, perspective FOV 32°, follow lerp 8/s. `func shake(strength: float, time: float) -> void`.
  - `Hero` (`CharacterBody3D`, group `"hero"`) — `func setup(class_id: String) -> void`; `var stats: StatBlock`; `var hp: float`; signals `hp_changed(float, float)`, `died`, `skill_cooldown(int, float, float)` (index, remaining, total); `func move_input(dir: Vector2) -> void`; `func use_skill(i: int) -> void`; `func dodge() -> void`; `func drink_potion() -> void`; `func take_hit(amount: int, from: Vector3) -> void` (ignored while invulnerable); `func is_invulnerable() -> bool`; `func enemies_in_play() -> Array` (group `"enemy"`).
  - Auto-attack: every `attack.interval / (1 + attack_speed)` s, if `Targeting.nearest_index` finds an enemy within `attack.range`, face it and attack (melee arc applies damage to every enemy in the arc; projectile classes spawn a `Projectile`). Attacks **don't stop movement**: `hero_anim.gd` drives an `AnimationTree` with a locomotion blend (`Idle`/`Running_A`) and a `OneShot` for attack/skill/cast animations filtered to the upper-body bones.
  - Dodge: 3.5 m dash in the move direction (or facing), 0.4 s invulnerable, 2 s cooldown, anim `Dodge_Forward`.
  - Potion: heals 35% max hp × (1 + `potion_heal`), consumes `save.potions`, 1 s internal cooldown.
  - Lifesteal and hp_regen applied from stats.
  - `Joystick` (Control) — a floating stick in the left 55% of the screen; emits `moved(Vector2)`; supports multi-touch (tracks its own touch index) so a skill can be tapped while moving. Keyboard input feeds the same `Hero.move_input`.
  - `HUD` — HP bar, level, hero name, potion button with count, pause button, 3 `SkillButton`s (radial cooldown sweep, rank pips, a lock icon below the unlock level) + a dodge button, bottom-right; a context button slot (`func set_context(label: String, cb: Callable)`) used by the overworld.

- [ ] **Step 1: Implement the files above.** Weapons: show the class weapon mesh baked into each GLB (`1H_Axe` for the Barbarian; hide `2H_Axe`, `Mug`, shield), or attach `assets/kaykit/weapons/*.gltf` to the hand bone via `BoneAttachment3D` where the GLB lacks it (Mage `staff`, Archer `crossbow_2handed`).

### Task 7: Skills, projectiles, effects

**Files:**
- Create: `scripts/game/skills/skill.gd` (base), one file per skill (`trumpo_whirlwind.gd`, `leap_slam.gd`, `sigaw.gd`, `kidlat.gd`, `orasyon_shield.gd`, `apoy_nova.gd`, `volley.gd`, `bitag.gd`, `ulan_ng_pana.gd`), `scripts/game/projectile.gd`, `area_effect.gd`

**Interfaces:**
- Produces: `class_name Skill extends RefCounted` — `func _init(def: Dictionary, hero: Hero)`; `func cooldown() -> float` (via `Cooldown.effective`); `func can_cast() -> bool`; `func cast(target: Node3D) -> void`; `func tick(delta: float) -> void`; `func has_legendary(id: String) -> bool` (checks the hero's equipped legendary_id). The skill registry is `const SKILLS := { "trumpo_whirlwind": preload(...), ... }` in `skill.gd`.
- `Projectile` (Area3D) — `func launch(from: Vector3, dir: Vector3, speed: float, damage_mult: float, owner_hero: Hero, pierce: int = 0, max_range: float) -> void`.
- `AreaEffect` (Node3D) — `func start(at: Vector3, radius: float, ticks: int, interval: float, mult: float, owner_hero: Hero, on_hit: Callable = Callable()) -> void`; draws a simple ring/particle VFX.

- [ ] **Step 1: Implement the 9 skills** with the `skills.json` values, rank scaling (+15% damage per rank above 1; cooldown via `Cooldown`), rank-5 bonuses, and the 6 legendary effects. Skills aim at the nearest enemy (`Targeting`); with no enemy, they fire in the facing direction (Leap Slam jumps 4 m forward). Visual feedback: hit flash (tint shader `emission_boost`), floating damage numbers (crits larger, yellow), small camera shake on Leap Slam / Apoy Nova.

### Task 8: Enemies and bosses

**Files:**
- Create: `scripts/game/enemy.gd`, `scenes/enemy.tscn`, `scripts/game/enemy_brains/brain.gd`, `swarm.gd`, `ambush.gd`, `chaser.gd`, `boss_duwende_king.gd`, `boss_giant_tiyanak.gd`, `scripts/game/loot_drop.gd`

**Interfaces:**
- Consumes: `Db.enemies()`, `CombatMath`, `LootRoller`, `Game.run`, `Hero.take_hit`.
- Produces:
  - `Enemy` (`CharacterBody3D`, group `"enemy"`) — `func setup(enemy_id: String, elite: bool, level: int) -> void` (hp and power scale ×(1 + 0.15 × (level − 1)), where level = the dungeon's recommended level); `func take_damage(amount: int, crit: bool, from: Vector3) -> void`; `func stun(t: float)`, `func root(t: float)`; signal `died(enemy: Enemy)`. On death: add XP to `Game.run.xp` (×2.5 if elite), mark the bestiary entry, play `Death_A`, fade out after 1.5 s, and drop loot via `LootDrop.spawn(...)`.
  - `Brain` — `func _init(enemy: Enemy)`, `func physics(delta: float) -> void`. `swarm`: chase with a separation steer from neighbours; melee at 1.2 m. `ambush`: hidden (invisible, no collision) until the hero is within 4 m, then plays `Skeletons_Awaken_Floor` and pounces (leap) for 1.5× damage. `chaser`: fast direct chase, short lunge. Bosses: a 2–3 attack rotation, each big hit preceded by a 0.8 s telegraph disc (`telegraph.gdshader`). **Duwende King**: ground slam (r 3.5), summon 4 duwende (max 8 alive), and a spin chase at <50% hp. **Giant Tiyanak**: burrow + emerge pounce at the hero's position (telegraph), a scream cone knockback, and frenzy (+40% speed) at <40% hp. Boss HP bar is shown at the top of the HUD.
  - `LootDrop` (Area3D) — `static func spawn(parent: Node, at: Vector3, kind: String, payload) -> LootDrop` where `kind` ∈ `"gold"|"potion"|"item"`. Gold and potions are magnet-collected within 2.5 m. Items show a vertical beam coloured by rarity (white/blue/purple/orange) and are collected by walking over them; collected items go to `Game.run.items`, with a toast showing the item name in its rarity colour.
  - Potion drops: 8% from normal enemies when `save.potions < save.potion_slots`.

- [ ] **Step 1: Implement the files above.** Tint each enemy by setting `tint.gdshader` as the material override on every MeshInstance3D surface (reuse one `ShaderMaterial` per enemy id + elite flag to keep draw state cheap). Elites get a faint emission and a ×1.3 scale.

### Task 9: CHECKPOINT — performance spike on the Redmi Turbo 3 (ask the owner first)

**Files:**
- Create: `scenes/debug/perf_spike.tscn` + `scripts/game/perf_spike.gd`, `export_presets.cfg` (presets `Android` and `Web`, as specified in Task 13 Step 1), `web/shell.html`

- [ ] **Step 1: Build the spike scene.** One 6×6-tile dungeon room built with `RoomBuilder` (Task 10; if not written yet, a flat floor + 4 walls + 4 torches is enough), a hero, and 20 enemies (mixed duwende/aswang/tiyanak) chasing it continuously (respawn on death), with an FPS + draw-call overlay (`Performance.get_monitor`). Also a second scene variant with 40 overworld props in view.
- [ ] **Step 2: Ask the owner** whether to run the checkpoint now (builds + their phone). Wait for a yes.
- [ ] **Step 3: Run all unit tests:** `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit`. Expected: all tests pass. Fix any failures before continuing.
- [ ] **Step 4: Export** a debug APK with the spike as the main scene and a web build (`--export-debug "Android" build/spike.apk`, `--export-release "Web" build/web/index.html`). Give the owner the APK to install (per their rule, don't drive their phone over adb without asking), and serve the web build locally for them to open on the phone over LAN.
- [ ] **Step 5: Record the results** in `docs/perf.md` (fps for the APK on `high`, the phone browser on `low`, desktop browser; draw calls; web download size). Pass = APK ≥ 55 fps sustained, phone web ≥ 30 fps, web < 40 MB. If it fails, reduce in this order: shadows → torch light count → `scaling_3d_scale` 0.6 → enemy animation update rate (`AnimationTree` process every other frame beyond 12 m) → mesh LOD. Write down what changed.

### Task 10: Dungeon runtime

**Files:**
- Create: `scripts/game/room_builder.gd`, `scripts/game/dungeon.gd`, `scenes/dungeon.tscn`, `scripts/ui/pause_menu.gd`, `scripts/ui/result_screen.gd`, `scripts/ui/dialogue_box.gd`, `scripts/ui/toast.gd`

**Interfaces:**
- Consumes: `Db.dungeon()`, `Game.run`, `Game.end_run`, `Hero`, `Enemy`, `StoryRunner`, `LootRoller`.
- Produces:
  - `RoomBuilder` — `static func build(room: Dictionary, origin: Vector3, parent: Node3D) -> Dictionary` returns `{entry_door: Node3D, exit_door: Node3D, spawn_points: Array[Vector3], bounds: AABB, side_door: Node3D or null}`. It lays KayKit floor tiles (4 m), walls with a doorway north (exit) and south (entry), a side doorway east when `side_room` exists, torches every ~8 m (capped by the quality profile's light limit), and decor, with StaticBody collision on walls and props.
  - `Dungeon` (scene root) — builds all rooms in a line along −Z, 6 m apart, with short corridors; the boss room is the last. Flow: enter → `StoryRunner` trigger `enter:<id>` → room 1. A room's doors lock while its waves are alive; the next wave spawns when the previous one dies; when the last wave dies, the exit door opens (sound + camera nudge). The side room (D2, only for the hero class it names) holds a story beat (`side_room:<id>`) and a chest (`chest` loot source). Boss room: a boss intro name card, then the fight; on boss death → guaranteed boss drop + gold; a first clear by this hero also spawns a bonus chest; trigger `boss_defeated:<id>`; then a portal back to the overworld that ends the run as `"clear"`.
  - Death → `Game.end_run("death")`. Pause menu → Resume / **Retreat** (`Game.end_run("retreat")`) / Settings / mute toggles.
  - `ResultScreen` — outcome title, time, XP gained + level-ups, gold, items kept (rarity-coloured), items lost (on death), auto-sold notice (Review Focus 1), and a Continue button → overworld at that entrance.
  - `DialogueBox` — portrait, speaker name, text with tap-to-advance, a **Skip** button; `func play(scene: Dictionary) -> void` (await-able signal `finished`); pauses combat while open.

- [ ] **Step 1: Implement the files above.** Rooms are all built when the dungeon loads (D2 is 5 rooms + side room, small enough).

### Task 11: Overworld

**Files:**
- Create: `scripts/game/overworld.gd`, `scenes/overworld.tscn`, `scripts/game/dungeon_entrance.gd`, `scripts/game/npc.gd`, `scripts/ui/inspect_card.gd`

**Interfaces:**
- Consumes: `Db.dungeons()`, `Db.npcs()`, `Readiness`, `Game`, `HUD.set_context`, `StoryRunner`, `Hero`.
- Produces:
  - `Overworld` — a 100 m × 230 m field (x −50..50, z +15..−215), built in code: a grass ground plane (simple StandardMaterial3D with subtle vertex colour variation), invisible boundary walls, a river at z ≈ −45 with two bridges, the **barrio** at the south (z 0..+15: 3 homes, the market building as Aling Nena's **sari-sari store**, a well = Lolo Kanor's **rest spot**), scattered trees/rocks/hills (seeded so the layout is the same every load, denser toward the north), dirt paths connecting the barrio to each entrance, and soft sun lighting. **Ambient aswang** (3–5, `ambient` loot source: small gold, no gear, 30% XP) wander north of the river and respawn on each overworld load. The hero spawns at `save.last_entrance` or the barrio.
  - `DungeonEntrance` — placed at `overworld_pos`, with a distinct prop per dungeon (D1 a hill mound, D2 a mountain with a dark mouth, D3 a big tinted tree, D4 the church, D5 a huge dark tree, D6 a ring of rocks with a red glow), and sealed ones get rock rubble + a chain-like barrier. Within 3 m it sets the HUD context button **Inspect**.
  - `InspectCard` (Control, modal) — the dungeon name, recommended level, number of rooms; a readiness chip per hero (green/yellow/red + level); enemy list (silhouette + "???" until in `save.bestiary`); boss (silhouette until in `save.bosses_beaten`); reward tier (max rarity colour) + gold range; this hero's record (cleared? best time); a hero picker (3 portraits; the selected one becomes `save.active_hero` and swaps the walking hero); **Enter** (`Game.begin_run`) and **Back**. Sealed: everything greyed out, "Sealed — the old seals still hold", Enter disabled.
  - `Npc` — idle animation, a **Talk** context button; Aling Nena opens the shop after her story scene (if any); Lolo Kanor's well refills potions to `potion_slots` for free, heals, saves, and lets you switch the active hero.
  - On the first overworld load per hero → trigger `arrive_barrio`.

- [ ] **Step 1: Implement the files above.**

### Task 12: Menus, stash, shop, settings, audio

**Files:**
- Create: `scripts/ui/title_screen.gd`, `scenes/title.tscn`, `scripts/ui/stash_screen.gd`, `scripts/ui/shop_screen.gd`, `scripts/ui/settings_screen.gd`, `scripts/game/audio.gd` (autoload `Audio`), `assets/ui/theme.tres`

**Interfaces:**
- Consumes: `Game.save`, `Roster.equip/unequip`, `Shop`, `Display`, `HeroStats`.
- Produces:
  - Title screen — Habulan wordmark (Kenney font), **Continue** (if a save exists) / **New Game** (confirm before overwriting), Settings. A slow camera orbit over a small dungeon diorama as the background.
  - `StashScreen` — opened from a HUD bag button (overworld only). Tabs per hero showing 3 equipped slots + stats (from `HeroStats`); a 60-slot grid of rarity-bordered items; tap an item → details (base power, affixes, legendary text, which classes can use it, who wears it) with **Equip** / **Unequip** and a stat-delta preview.
  - `ShopScreen` — sell items (shows `Shop.sell_price`; equipped items are disabled with a reason), buy a potion slot (`Shop.slot_upgrade_price`, disabled at 6).
  - `SettingsScreen` — music, sfx, quality (`high`/`low`), stored in `save.settings`.
  - `Audio` — `func sfx(name: String, at: Vector3 = Vector3.INF) -> void`, `func music(track: String) -> void` (crossfade 1 s); respects the settings.
  - Theme — dark earthy panels, Kenney Future font, rarity colours `#e8e8e8 #4aa3ff #b05cff #ff9a2e`, touch targets ≥ 56 px.

- Saving: call `Game.persist()` after every equip/unequip, sale, slot purchase, well visit, settings change and run end (spec: autosave on returning to the overworld and on stash/shop changes).

- [ ] **Step 1: Implement the files above** and wire `main.tscn` → title → overworld.

### Task 13: Release pipeline

**Files:**
- Create/Modify: `export_presets.cfg`, `web/shell.html`, `scripts/release.sh`, `.github/workflows/release.yml`

- [ ] **Step 1: `export_presets.cfg`.** Preset `Android`: arm64-v8a only, package `dev.kdgbduyu28.habulan`, name Habulan, portrait, min SDK 24, version from `project.godot` `application/config/version` (`0.1.0`), Gradle build off, the debug keystore signs. Preset `Web`: single-threaded, custom HTML shell `web/shell.html` (dark background, a centred canvas, a loading bar in the Habulan colours), exclude `tests/*`, `tools/*`, `docs/*`, `addons/gut/*`.
- [ ] **Step 2: `scripts/release.sh`** modelled on `../presyo/scripts/release.sh`: default = run unit tests, export Web to `build/web`, deploy with `npx --yes wrangler@4 pages deploy build/web --project-name habulan` (create the project if missing; if `habulan` is taken, use `habulan-ph` and update the README); `--no-deploy` builds only; `--apk[=vX.Y.Z]` checks for a clean tree + pushed branch, tags, and pushes the tag (same guards as Presyo).
- [ ] **Step 3: `.github/workflows/release.yml`** on `v*` tags + `workflow_dispatch`: ubuntu-latest; download the Godot 4.7.2 linux x86_64 editor + export templates (cache them); `godot --headless --import`; run the GUT tests; generate a debug keystore with `keytool` (or use the `ANDROID_KEYSTORE_*` secrets if set, as in Presyo); set `export/android/android_sdk_path` in the editor settings to `$ANDROID_SDK_ROOT`; `--export-release "Android" build/Habulan-<tag>.apk`; also export Web and attach `habulan-web-<tag>.zip`; publish a GitHub Release with both (`softprops/action-gh-release`).

### Task 14: CHECKPOINT — full verification, then hand over

- [ ] **Step 1: Run every unit test** (command from Task 9 Step 3). Expected: 0 failures.
- [ ] **Step 2: Headless import and smoke test:** `Godot --headless --path . --quit-after 600 res://scenes/main.tscn` with `--verbose`. Expected: no script errors in the output.
- [ ] **Step 3: Export Web** (`./scripts/release.sh --no-deploy`), serve `build/web` from the browser preview, and play through: new game → arrive_barrio scene → walk → inspect D1 (readiness chips, silhouettes) → enter → clear 3 rooms + the Duwende King → result screen → stash/equip → shop sell → well refill → switch to the Mage → D2 with its side room → a death → retreat via pause. Check `read_console_messages` for errors and the web build size (< 40 MB). Screenshot the overworld, the inspect card, combat and the result screen.
- [ ] **Step 4: Desktop-browser check:** a wide window shows the centred portrait column; WASD/1/2/3/Space/Q/E/Esc work.
- [ ] **Step 5: Report to the owner** with the screenshots and test results. **Ask** before committing and pushing; on a yes: `git add -A && git commit -m "feat: Habulan first playable slice"` (with the attribution trailer), `git push -u origin main`. Deploy (`./scripts/release.sh`) and tag the APK (`--apk=v0.1.0`) only when the owner says so.
