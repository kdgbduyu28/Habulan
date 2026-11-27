# Habulan 3D — Plan 4: World 1 content Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** World 1 becomes playable from the world map:
- The six levels in order: 1-1 Old Footpath, 1-2 Broken Bridge, 1-3 Lantern Clearing,
  1-4 Abandoned Hamlet, 1-D Cursed Forest Shrine and 1-B Aswang.
- A forest look, with NPCs and the hamlet side quests.
- The Spirit Lantern and its replay routes, plus the secrets.
- The Aswang boss fight.

Each level runs 8–15 minutes (the boss level is shorter), and any hero can finish every
level. Each has at least one extra per hero.

**Architecture:**
- **Levels:** levels stay **grid layouts**, so the validator and solver stay exact. A level
  key `"theme": "forest"` makes the builder dress it as a forest:
  - Walls render as tree clusters and rocks, floors get grass tint and slight vertex noise,
    and void cells become water or abyss.
  - Bridges are a new walkable piece.
  - Decor markers add lanterns, huts and props.
  - This replaces the spec's heightmap idea, which the spec leaves to the builder. A
    heightmap can't be validated cell by cell.
- **NPCs and boss:** NPCs are interactable markers that talk through `DialogueBox` and
  give/claim quests. The Aswang is an `Enemy` subclass with a pure phase brain.

**Tech Stack:** Godot 4.7.2, GDScript, Compatibility renderer, GUT.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md`. Read the
sections "World 1", "Puzzle rule", "World 1 enemies", "Boss: ASWANG", "NPCs" and
"Anti-goals". Plans 1–3 are in `docs/superpowers/plans/`, and the deferred items are in
`docs/plan1-followups.md`. That file includes the Plan 3 parked item: the boss heart drop
must go through `save.opened`.

## Global Constraints

Plans 1–3 Global Constraints still apply. On top of those:

- **Owner's working rule:**
  - Implementers don't run Godot, GUT, smoke or exports.
  - The controller runs everything in Task 13.
  - Never push, tag or release without the owner's word.
- **Commits:** one local commit per task on `habulan-3d`, with the trailer
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Validation:** every World 1 layout must return **0 validator errors**, with
  `extras_required` true. That means every hero reaches the exit and every hero has an extra
  only they can collect. `tests/integration/test_world1.gd` asserts this for all six levels.
- **Size and length:**
  - Outdoor levels 1-1…1-4: grids of at most **64×40** cells (128×80 m).
  - 1-D: at most 48×48. 1-B: an arena of at most 24×24.
  - Each of 1-1…1-D has **3–5 checkpoints**. 1-B has one checkpoint, outside the arena door.
- **Originality:** all names, dialogue, quest text and folklore are original. No layouts from
  any existing game. Filipino names are used as in the spec.
- **Palette:**
  - Forest floor `#3b4a3f`, path `#5a5340`, tree cluster `#1f3a2a`, rock `#4a4a52`.
  - Water `#1d3b52` (alpha 0.85), bridge planks `#6b4f33`.
  - Lantern flame `#ffb347` (unlit lanterns `#3a3a3a`), spirit light `#9fe8ff`.
- **Recommended levels** (Plan 3): 1-1 → 1, 1-2 → 1, 1-3 → 2, 1-4 → 2, 1-D → 3, 1-B → 4.
  Clearing every level once with no purchases must be enough for the Aswang. That is a spec
  anti-goal; Task 12 checks it with a balance note.

## Review Focus

1. **A level authored so one hero is stuck.** For example, a switch only reachable past a
   cracked wall: the validator must catch it before any human does. Test: Task 7–12
   `test_world1.gd::test_<level>_validates` (one per level).
2. **The Aswang's shadow doubles with no fair tell.** For each hero, the real body must be
   identifiable:
   - its floor shadow is drawn only under the real one;
   - Teks's reveal marks it;
   - a Nene spark lights it for 3 s.

   Damage to a double does nothing visible except dispelling it. Test: Task 5
   `test_aswang.gd::test_only_real_casts_shadow`, `::test_spark_marks_real`,
   `::test_reveal_marks_real`.
3. **The Spirit Lantern used before owning it, or a lantern route on the main path.** The
   quick item only appears once the item is owned. The validator rejects a `lantern`-only
   hidden route that the exit depends on. Test: Task 3
   `test_puzzle_solver.gd::test_lantern_route_never_main_path`.
4. **Talking to an NPC mid-combat, or with the dialogue open when an enemy attacks.** The
   dialogue pauses the tree, so no damage lands while it is open. Interact is refused while
   an enemy within 8 m is winding up or attacking. Test: Task 2
   `test_npc.gd::test_talk_refused_during_attack`.
5. **Replaying 1-B after the first win.** The boss fight can be replayed, but the heart
   container and Spirit Lantern are given once, through `save.opened` and `save.upgrades`.
   Test: Task 5 `test_aswang.gd::test_rewards_once`.

---

### Task 1: Forest theme, bridges, water and decor

**Interfaces:**
- **New piece `bridge`:** walkable at its `h`. It draws planks with rope rails, and its
  collision is a floor slab. Add it to `LevelLayout.PIECES` and `WALKABLE`.
- **New piece `water`:** not walkable. It draws a translucent plane at `h − 0.3` with a
  gentle UV scroll. Entering it counts as a fall-out (−1 heart, back to safe ground), the
  same as void.
- **Level key `"theme"`:** `"dev"` (default, today's look) or `"forest"`. For `forest`:
  - **Walls:** each wall cell is drawn as a cluster of 2–3 cone trees, at random positions
    seeded from the cell. Wall cells next to floor at a different height draw as rock faces
    instead, so ledges still read. Collision is unchanged (the wall box).
  - **Floors:** grass tint with ±0.06 m vertex jitter on the top face (seeded). Cells listed
    in the level key `"path": [[c, r], …]` or legend `"path": true` use the path colour.
  - **Void:** a dark abyss with mist.
  - **Lighting:** the moonlit environment from the spec, with an emissive night sky colour.
- **Decor markers** (no gameplay): `lantern` (`lit`; a small post light), `hut` (`size`
  1–2 cells, on wall cells), `rock`, `log`, `shrine_stone`. Builder only; the validator
  ignores them except to check the cell is in the grid.
- **Performance:** trees and rocks are batched into one `MultiMeshInstance3D` per mesh type
  per level. There must be no per-tree node.

- [ ] **Tests:** `test_level_builder.gd`:
  - `test_bridge_walkable_and_solid`
  - `test_water_is_fall_out`
  - `test_forest_walls_use_multimesh` (count MultiMeshInstance3D ≤ 6, no per-tree nodes)
  - `test_forest_theme_is_deterministic` (the same seed gives the same transforms)
  - `test_layout_validator.gd::test_bridge_counts_as_walkable`
- [ ] **Commit** `feat: forest theme, bridges, water and decor markers`

### Task 2: NPCs, in-level quests and quest items

**Interfaces:**
- **Marker `npc`:**
  - Fields: `npc_id`, `name`, `color`, `dialogue` (a dialogue id), `offers: [quest ids]`,
    `claims: [quest ids]`, and `tao_stall: bool`.
  - It is built as a `Figure` with a name `Label3D`, plus an Area3D in group `"interactable"`
    whose `prompt()` reads "Talk".
- **Talking:**
  1. Play the dialogue.
  2. Then: accept every offered quest that is available, through `QuestBook.accept`.
  3. Claim every claimable quest the NPC lists, through `QuestBook.claim`, with a toast.
  4. When `tao_stall` is set, open the Tao panel (Plan 3 `TaoPanel`) over the level, which
     stays paused.
  - Talking is refused, with the prompt greyed, while any enemy within 8 m is in windup or
    attack.
- **Markers `quest_item`** (`item`, `quest`) and **`trap`** (`quest`):
  - A quest item is collected on touch.
  - A trap is "disarmed" on interact, which takes 0.8 s and plays a tween.
  - Both record into `LevelResult` (`quest_items: PackedStringArray`, `interacts: Dictionary`)
    and are one-time through `save.opened`.
- **New quest goal types:** `collect_item {item}` and `interact {target, count}`.
- **The three 1-4 side quests**, added to `quests.json` with giver `"villager"`:
  - `s_lost_charm`: find the lost charm. Reward: gold 60 and the charm `heart_charm`, given
    free.
  - `s_hunter_trap`: disarm 3 old traps. Reward: gold 50, metal_scraps 4.
  - `s_keepsake`: recover the family keepsake from a hidden chest. Reward: gold 80, xp 40.
- **Dialogue ids** go in `dialogue.json`: `npc_lola_ines`, `npc_mang_tonyo`, `npc_aling_rosa`,
  `npc_ermitanyo_hamlet`, `npc_tao_stall`, plus claimed lines.

- [ ] **Tests:** `test_npc.gd`:
  - `test_talk_accepts_offers`
  - `test_talk_claims_completed`
  - `test_talk_refused_during_attack`
  - `test_trap_disarm_counts`
  - `test_quest_item_once`
  - `test_tao_stall_opens_panel`
  - `test_quest_book.gd`: `test_collect_item_goal`, `test_interact_goal`
- [ ] **Commit** `feat: NPCs, in-level quests, quest items and traps`

### Task 3: Spirit Lantern, lantern routes and secrets

**Interfaces:**
- **Spirit Lantern:**
  - A key item `spirit_lantern` in `save.upgrades`, granted by 1-B (Task 5).
  - Once owned, it gets a fixed **extra quick slot entry** that doesn't use consumable
    slots. Pressing it reveals all `"hidden"` nodes within **6 m** for **8 s**, with a
    **12 s** cooldown.
  - All heroes can use it.
  - Teks's reveal is unchanged and stronger: 8 m, 10 s, and it also reveals enemies.
- **Lantern routes:**
  - `hidden` and `chest` markers get `lantern: true`. Such nodes respond only to the Spirit
    Lantern (Teks's reveal also works on them), and they are invisible otherwise.
  - The solver gets a `has_lantern` flag (default false). The validator runs it with
    false, so lantern routes never count for the exit, and once with true, only to check
    that every lantern route leads somewhere reachable.
  - Validator error: `"lantern route '<id>' is on the main path"` when removing its cells
    breaks exit reachability.
- **Marker `secret`** (`secret_id`): a small glowing stone, collected on touch into
  `result.secrets`. World 1 secrets:
  - `sec_hunters_cache` (1-2): it is a chest.
  - `sec_waterfall_shrine` (1-3): behind a waterfall, which is a `hidden` wall with
    `lantern: true` or reveal.
  - `sec_folklore_1` (1-1), a folklore pickup.
  - `sec_hamlet_shortcut` (1-4): see below.
- **Shortcut:**
  - A `gate` marker gets `flag: "<save flag>"`. Such a gate opens at load when
    `save.flags[flag]` is set.
  - A switch marker gets `sets_flag: "<flag>"`, which writes the flag through
    `LevelResult.flags`, applied on any outcome.
  - In 1-4, a switch past the shrine-side end sets `shortcut_1_4`. On replays, the gate near
    the 1-4 start is open, giving a short walk to the exit.
  - `SaveGame` gains a `flags` dictionary that round-trips.

- [ ] **Tests:**
  - `test_puzzle_solver.gd`:
    - `test_lantern_route_never_main_path`
    - `test_lantern_route_reachable_with_lantern`
  - `test_quick_items.gd`:
    - `test_spirit_lantern_hidden_until_owned`
    - `test_spirit_lantern_reveals_6m_8s_cooldown_12`
  - `test_save.gd::test_flags_round_trip`
  - `test_game_flow.gd::test_flag_gate_open_on_replay`
- [ ] **Commit** `feat: spirit lantern, lantern routes, secrets and flag shortcuts`

### Task 4: Spirit lanterns, shrine key and the root gate

**Interfaces:**
- **Marker `spirit_lantern_post`:**
  - A brazier variant: a tall post with a cage. It is lit by spark, by a lit torch, or by
    interacting while holding nothing: a 3 s "kindle" where the hero stands still and any hit
    cancels it. That last option is the all-hero fallback.
  - It is a gate source and lights a 6 m area. A lit post is a `"light_source"`, so wisps
    near it become visible.
- **Marker `key_item`** (`item: "shrine_key"`): a pickup into `save.upgrades`.
  - 1-D's entry gate has `requires_item: "shrine_key"`. It shows as locked, with the prompt
    "Needs the shrine key", until the key is owned, then opens.
  - The validator treats a `requires_item` gate as open, because progression order is
    enforced by the campaign unlocks.
- **Marker `lever`:**
  - With `weight: "heavy"`, only a hero whose puzzle block has `heavy_block` can pull it
    (Totoy). It holds a gate open permanently.
  - In layouts it always sits next to a block-plus-plate alternative wired to the same gate
    with `mode: "any"`. This is the spec's Root Gate: "Totoy braces it; others use a block
    plus a plate".
  - Solver: a heavy lever activates for `heavy_block` heroes when adjacent to a reached cell.

- [ ] **Tests:**
  - `test_puzzle_objects.gd`:
    - `test_kindle_lights_post_and_hit_cancels`
    - `test_lit_post_reveals_wisp`
    - `test_key_gate_locked_until_key`
    - `test_heavy_lever_only_totoy`
  - `test_puzzle_solver.gd`:
    - `test_root_gate_any_mode_all_heroes`
    - `test_requires_item_gate_open_in_solver`
- [ ] **Commit** `feat: spirit lantern posts, shrine key and heavy levers`

### Task 5: The Aswang boss

**Interfaces:**
- **`data/enemies.json` `aswang`:** brain `"boss_aswang"`, hp **600**, poise 200, speed 5,
  colour `#3a1f2e` with red eyes. Phases change at **66 %** and **33 %**. Gold 0.
- **Rewards:** the boss drops nothing. Rewards come from the clear through a `heart` marker
  and a `key_item` (`spirit_lantern`) spawned on death, so both are one-time through
  `save.opened`. This closes the Plan 3 parked item.
- **`class_name AswangBrain`** (pure):
  - `decide(phase, state, state_time, dist, …) -> String`.
  - `phase_for(hp, max_hp) -> int`.
  - `windup_for(phase) -> float`: P1 1.0, P2 0.9, P3 0.7.
  - States: `stalk`, `screech` (the tell), `dive`, `recover` (2.0 s P1, 1.6 s P2, 1.2 s P3;
    the fair window), `douse` (P2 entry: puts out the arena lanterns), `summon_doubles` (P2
    and P3 entry).
- **`Aswang extends Enemy`:**
  - It flies at 2.5 m and circles the arena edge in `stalk`.
  - `screech`: a big red flash plus a label, and the dive target locks.
  - `dive`: a straight line at 14 m/s to the locked point, with a damage_q 4 hitbox. It is
    blockable by Totoy, and a timed block staggers it.
  - `recover`: it lands for the recover time at ground height, so every hero's melee can
    reach it.
  - Entering P2 douses every `spirit_lantern_post` in the arena (they can be re-lit) and
    spawns **2 shadow doubles** (P3: 3).
  - **Doubles:** a `ShadowDouble extends Enemy` with hp 1. It copies the boss's movement
    pattern offset around the arena, and it dives with the same tells for damage_q 2. One hit
    dispels it with a puff.
  - **Tells for the real body:**
    - Only the real one has a blob shadow decal under it.
    - The real one is the only one in `"lockable"` while doubles exist, unless revealed.
    - Teks's reveal adds a "!" marker to the real one for 6 s.
    - A Nene spark hit on a double does nothing extra; on the real one it lights it (emissive
      outline) for 3 s.
  - Doubles respawn 10 s after all are dispelled while P2/P3 last.
  - The HUD boss bar shows it through `show_boss("Aswang", self)`.
  - **Death:** a sink plus a scream, then the `heart` and `spirit_lantern` key item appear at
    the arena centre and the `after_boss` dialogue plays after pickup.

- [ ] **Tests:**
  - `test_aswang_brain.gd` (unit):
    - `test_phase_thresholds`
    - `test_screech_precedes_dive`
    - `test_recover_windows_per_phase`
    - `test_p2_entry_douses_then_summons`
  - `test_aswang.gd` (integration, on fixture `data/levels/test-boss.json`):
    - `test_only_real_casts_shadow`
    - `test_spark_marks_real`
    - `test_reveal_marks_real`
    - `test_double_dies_in_one_hit`
    - `test_lid_timed_block_staggers_dive`
    - `test_rewards_once`
- [ ] **Commit** `feat: the Aswang boss with shadow doubles`

### Task 6: Level intros, objectives and elites

**Interfaces:**
- Level key `"intro_dialogue"`: played once per save when the level first loads, tracked in
  `save.seen`. 1-1 uses `intro_1_1` (Ermitanyo over the radio: "the old footpath…"), and 1-B
  uses `pre_boss`.
- `objective` markers in order: when the hero gets within 3 m of the active one, the next
  becomes active. The HUD line and compass already follow the active one (Plan 3).
- `enemy` markers accept `kind: "root_husk_elite"`. 1-3's elite is placed with
  `elite: true`, which shows an "Elite" label and the boss bar while it's in range.
- **Encounter triggers:** marker `encounter` (`enemies: [ids]`, `gates: [ids]`).
  - When the hero enters its cell, the listed enemies wake (`alert()`), and the listed gates
    close behind the hero.
  - The gates open again when every listed enemy is dead.
  - The solver treats encounter gates as open, because fights are always winnable.
  - 1-1's closing clearing fight uses it.

- [ ] **Tests:** `test_level_flow.gd`:
  - `test_intro_dialogue_once`
  - `test_objectives_advance`
  - `test_encounter_locks_and_releases`
  - `test_elite_shows_boss_bar`
- [ ] **Commit** `feat: level intros, objective chains, encounters and elites`

### Tasks 7–12: The six World 1 layouts

Each task authors one layout in `data/levels/<id>.json`, with `theme: "forest"`
(1-D: `"theme": "shrine"`, which reuses the forest look with stone walls `#4a4a52` and a
roof), its dialogue lines, and its `test_world1.gd` test. Each layout has a `notes` string
that walks the route per hero and lists every extra, secret and checkpoint.

Authoring rule: build the main path first and validate it in your head against the solver
rules (read `scripts/core/puzzle_solver.gd` and `layout_validator.gd`). Then add the extras,
each behind its hero's verb. Then add the decor.

Every `test_<id>_validates` asserts:
- 0 validator errors;
- 3–5 checkpoints (1-B: 1);
- at least 1 extra per hero;
- at least the enemies listed below;
- the size limit.

| Task | Level | Must contain (spec table) |
|---|---|---|
| 7 | **1-1 Old Footpath** | Starting camp with Ermitanyo (npc, intro). A footpath that teaches movement, a ledge, a crawl gap, a push block, then the first imps (2, then 3). A lock-on practice imp. The first checkpoint. Folklore page `sec_folklore_1`. Ends with an encounter in a clearing: 4 imps + 1 husk, gates close, then the exit. |
| 8 | **1-2 Broken Bridge** | A ravine with a broken bridge. The first two-step puzzle: push a light block onto a plate, which lowers a bridge section (a gate-style bridge: a `gate` with `style: "bridge"` that rises from the water instead of dropping). A switch across the ravine (lid, shot or spell). Shadow bats (2 groups of 3). The optional riverbank branch to `sec_hunters_cache` (chest). The ending: the bridge is repaired, which is the gate to the exit. |
| 9 | **1-3 Lantern Clearing** | Three `spirit_lantern_post`s spread around a large clearing (main quest: light all three, `mode: "all"` on the exit gate). Root-bound husks (3+). Lantern wisps (2+) near unlit posts. The **elite** big husk guarding the third post. `sec_waterfall_shrine` behind a lantern or reveal waterfall. After all three are lit, a trail reveals the shrine key's direction (a `trail` marker toward the exit). |
| 10 | **1-4 Abandoned Hamlet** | Huts (decor), villagers Lola Ines, Mang Tonyo and Aling Rosa (npcs giving the 3 side quests), and a Tao stall npc. The lost charm (`quest_item`), 3 traps, and the keepsake in a hidden chest. The **spirit nest** arena (its death opens the way to the shrine key). The `key_item` shrine_key. The shortcut switch `sets_flag: "shortcut_1_4"` past the key, plus a flag gate near the start. |
| 11 | **1-D Cursed Forest Shrine** | The entry gate needs the shrine key. **Entry Hall:** an imp group, a lock-on test. **Lantern Room:** flame marks as a hidden path with a `trail` of lantern smoke, so every hero can cross and Teks's reveal shows it fully. **Split Walkway:** a switch reachable by any hero. **Root Gate:** a heavy lever plus a block-and-plate alternative, `mode: "any"`. **Spirit Gallery:** a two-step puzzle using every verb with per-hero solutions: a timed switch (hold 5), a plate, a wood barrier and a brazier. A checkpoint before the boss door, which is the exit. |
| 12 | **1-B Aswang** | A round arena (wall ring), 4 `spirit_lantern_post`s at the edge (lit at start), and a checkpoint plus the start outside a short corridor. The Aswang enemy at the centre. The exit appears only after death: `exit` marker `hidden_until_boss: true`. One extra per hero in an alcove off the corridor. **Balance note in `notes`:** list the expected player level (4) and the gear for a first-clear-only run, and confirm the fight is winnable at level 4 with no upgrades. |

- [ ] Each task: write the layout, dialogue, `test_world1.gd::test_<id>_validates` and a
  `notes` route. **Commit** `feat: World 1 level <id>`.
- [ ] Task 12 also adds `tools/smoke.sh` entries for all six levels with `--hero=totoy`, and
  for 1-1 and 1-B with `nene` and `teks` too.

### Task 13: Verification (controller)

- [ ] `--import`, GUT (all pass), and smoke (every entry ok).
- [ ] `--write-movie` screenshots of each level's start and of the boss in each phase, using
  dev helpers in `tools/dev/`. Fix visual problems such as a camera inside trees, unlit
  areas or z-fighting.
- [ ] Report to the owner. Release `0.2.0-alpha.4` (or `v0.2.0` if the owner says World 1 is
  done) **only on their word**.
