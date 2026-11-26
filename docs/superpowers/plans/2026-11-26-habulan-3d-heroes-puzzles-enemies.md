# Habulan 3D — Plan 2: Heroes, puzzles, enemies Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** All three heroes are playable and feel different. Totoy has the arnis and lid from
Plan 1. Nene has the slingshot and four ammo types, and Boy Teks has cards plus four spells
paid for with focus. A puzzle-object set covers every verb in the spec's table, and the
validator proves that each hero can finish each level and that every level has a hero-only
extra for each hero. The rest of World 1's enemies arrive (shadow bats, root-bound husks,
the lantern wisp), along with the elite husk and the spirit-nest mini-boss. Melee enemies
path around walls on a baked navmesh.

**Architecture:** The Plan 1 split stays. Pure rules live in `scripts/core/` and are tested
with GUT: puzzle logic, the per-hero solver, focus, ammo/spell cycling and the new enemy
brains. Scene code in `scripts/level/` calls those rules. Every hero attack is a `HitInfo`
carrying `source`, `element` and `heavy`. Puzzle objects get a `Hurtbox` like enemies do,
so one hit path serves enemies and puzzles. Gates listen to their linked sources through
the layout's `links`.

**Tech Stack:** Godot 4.7.2, GDScript, Compatibility renderer, GUT, NavigationServer3D.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md` (read it
first, especially "The three heroes", "Puzzle rule" and "World 1 enemies"). Plan 1 is at
`docs/superpowers/plans/2026-11-26-habulan-3d-foundation.md`, and its open minors are in
`docs/plan1-followups.md`.

## Global Constraints

Plan 1's Global Constraints still apply: engine, units, layers, input map, quarters,
stamina and originality. The one change is the owner's running rule below. On top of those:

- **Owner's working rule:**
  - Implementers write code and tests but **do not run Godot, GUT, smoke or exports**.
  - All running is batched into Task 13. It runs only when the owner asks; the owner tested
    Plan 1 on their phone and asks for a release when they want one.
  - Never claim something works before Task 13.
- **Commits:** one local commit per task on branch `habulan-3d`, with the trailer
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. **Never push, tag or deploy**
  in Tasks 1–12.
- **Hero ids and kits:**
  - `data/heroes.json` `kit`: totoy → `"totoy"`, nene → `"nene"`, teks → `"teks"`. Teks's
    display name becomes **"Boy Teks"**, dropping "& Trumpo".
  - An unknown kit id falls back to Totoy's kit with a `push_warning`.
- **Hit sources** (`HitInfo.source`): `"melee"`, `"lid"`, `"shot"`, `"card"`, `"spell"`.
  **Elements** (`HitInfo.element`): `""`, `"pebble"`, `"seed"`, `"resin"`, `"spark"`,
  `"gust"`.
- **Hero puzzle reach**, in cells (1 cell = 2 m), measured centre to centre:

  | Hero | Sources and range | Heavy block | Breaks | Ignites (source) | Reveal |
  |---|---|---|---|---|---|
  | totoy | melee 1, lid 5 | yes | wood, cracked | no | no |
  | nene | melee 1, shot 8 | no | — | yes (shot) | no |
  | teks | melee 1, card 2, spell 5 | no | — | yes (spell) | yes |

  This table lives in `data/heroes.json` under each hero's `puzzle` key, and the solver and
  the kits both read it from there.
- **Focus (Teks only):**
  - Max **100**, regen **2/s** with no delay. Refills to full at a checkpoint and on respawn.
  - Spell costs: reveal **20**, spark **15**, gust **15**, ward **25**.
- **Nene ammo** (cycle order): `pebble` → `seed` → `resin` → `spark`. **Teks spells** (cycle
  order): `reveal` → `spark` → `gust` → `ward`. Each starts on the first entry, and every
  entry is available from the start.
- **Placeholder colours:**
  - Switch `#c9b458`, plate `#8a8f99`, gate `#5b4636`.
  - Barrier: wood `#7a5230`, cracked `#6e6e6e`.
  - Brazier `#3d3d3d` (flame `#ff9a3c`), torch `#a0522d`.
  - Hidden platform `#7fd1ff` (alpha 0.35 when not revealed), trail wisp `#9fe8ff`.
  - Extra pickups use the hero's colour.
  - Shadow bat `#2b2440`, root husk `#5a4630`, elite husk `#3e2f22`, lantern wisp
    `#9fe8ff`, spirit nest `#4a2f5a`.

## Review Focus

1. **A timed switch closes while the hero is walking through the gate.** The gate must
   never close on the hero. It stays open until the hero's capsule has cleared its cell,
   then closes. Test: Task 4 `test_puzzle_objects.gd::test_gate_waits_for_hero_to_clear`.
2. **A Nene or Teks shot hits a switch through a wall.** Projectiles stop at world geometry;
   the lid now does too (a Plan 1 follow-up). Test: Task 3
   `test_projectile.gd::test_stops_at_wall`.
3. **The solver says solvable, but the hero can't reach the block or switch.** It must use
   the same reachability as the exit check, so a block behind a closed gate can't satisfy a
   plate. Test: Task 5 `test_puzzle_solver.gd::test_block_behind_gate_does_not_count`.
4. **Focus runs out mid-cast, or Teks casts with too little focus.** The spell doesn't fire,
   no focus is spent, and the HUD bar flashes. It never goes negative. Test: Task 2
   `test_focus.gd::test_cannot_cast_without_focus`.
5. **A hidden wisp kills you from the dark with no warning.** Its wind-up always glows,
   even while hidden. Test: Task 9 `test_enemy_brain.gd::test_ranged_windup_always_visible`,
   which checks that `RangedBrain.windup_visible()` is always true.

---

## File map

**Create:**
```
scripts/core/focus.gd              Teks focus meter (pure)
scripts/core/cycler.gd             ammo / spell cycling (pure)
scripts/core/puzzle_logic.gd       switch hold timers, plate weight, gate mode (pure)
scripts/core/puzzle_solver.gd      per-hero fixpoint reachability over puzzle markers (pure)
scripts/core/flier_brain.gd        shadow bat decisions (pure)
scripts/core/ranged_brain.gd       lantern wisp decisions (pure)
scripts/core/nest_rules.gd         spirit nest waves and open window (pure)
scripts/level/hero_traversal.gd    ledge / ladder / push / crawl helpers moved out of hero.gd
scripts/level/projectile.gd        shared straight projectile (Nene shots, Teks cards/spark, wisp orb)
scripts/level/kits/nene_kit.gd     jab/kick, aim + slingshot, ammo cycle
scripts/level/kits/teks_kit.gd     cards, cast, spell cycle, ward
scripts/level/objects/switch.gd
scripts/level/objects/plate.gd
scripts/level/objects/gate.gd
scripts/level/objects/barrier.gd
scripts/level/objects/brazier.gd
scripts/level/objects/torch.gd
scripts/level/objects/hidden_platform.gd
scripts/level/objects/trail.gd
scripts/level/objects/extra_pickup.gd
scripts/level/objects/seed_spot.gd
scripts/level/enemies/bat.gd
scripts/level/enemies/wisp.gd
scripts/level/enemies/spirit_nest.gd
data/levels/dev-puzzles.json
data/levels/dev-enemies.json
tests/unit/test_{focus,cycler,puzzle_logic,puzzle_solver,flier_brain,ranged_brain,nest_rules,projectile}.gd
tests/integration/test_{puzzle_objects,hero_kits,enemy_roster}.gd
```

**Modify:**
- `scripts/level/hero.gd`
- `scripts/level/hit_info.gd`
- `scripts/level/kits/{hero_kit,totoy_kit}.gd`
- `scripts/level/enemies/enemy.gd`
- `scripts/level/{level,level_builder,lock_on,follow_camera}.gd`
- `scripts/core/{level_layout,layout_validator,targeting,vitals,enemy_brain}.gd`
- `scripts/ui/{hud3d,touch_controls3d}.gd`
- `data/{heroes,enemies}.json`, `data/levels/dev-room.json`
- `tools/smoke.sh`, `docs/plan1-followups.md`

---

### Task 1: Split hero.gd and clear the Plan 1 traversal follow-ups

Move code only, with no behaviour change, so Nene, Teks and the torch can touch `hero.gd`
safely.

**Files:**
- Create: `scripts/level/hero_traversal.gd`
- Modify: `scripts/level/hero.gd`, `scripts/level/level_builder.gd`, `docs/plan1-followups.md`
- Test: `tests/integration/test_level_flow.gd` (must keep passing unchanged)

**Interfaces:**
- Produces:
  - `class_name HeroTraversal extends RefCounted` with `var hero: Hero`.
  - It holds the ledge, ladder, push and crawl methods now in `hero.gd`:
    - `try_ledge()`, `wants_ledge() -> bool`
    - `try_ladder(wish: Vector3) -> bool`, `tick_ladder(delta, inp)`
    - `try_push(wish: Vector3) -> bool`, `tick_push(delta)`
    - `update_crawl()`
  - `Hero` keeps a `var traversal := HeroTraversal.new()` and calls into it. Public `Hero`
    members stay exactly as they are; other files and tests use them.
- Consumes: none new.

- [ ] **Step 1:** Move the methods. Keep every constant on `Hero`, and refer to them as
  `Hero.LEDGE_TIME` and so on. `hero.gd` ends under **380 lines**.
- [ ] **Step 2:** Follow-ups:
  - Ladder grab threshold `dot > 0.7` → `dot > 0.75`.
  - `LevelBuilder` adds the crawl lid body to group `"no_ledge"`.
  - Strike both lines in `docs/plan1-followups.md`.
- [ ] **Step 3:** Reviewer check: every call site still resolves, and no state variable was
  duplicated between `Hero` and `HeroTraversal`. State stays on `Hero`; the helper reads and
  writes `hero.*`.
- [ ] **Step 4: Commit** `refactor: move hero traversal into HeroTraversal`

### Task 2: Hit tags, focus and cycling

**Files:**
- Create: `scripts/core/focus.gd`, `scripts/core/cycler.gd`
- Modify: `scripts/level/hit_info.gd`, `scripts/core/vitals.gd`, `data/heroes.json`
- Test: `tests/unit/test_focus.gd`, `tests/unit/test_cycler.gd`

**Interfaces:**
- Produces:
  - `HitInfo` adds `source: String = "melee"`, `element: String = ""`, `heavy: bool = false`
    and `slow: float = 0.0` (speed multiplier while resin holds). `duplicate_info()` copies
    them too.
  - `class_name Focus extends RefCounted`:
    - Constants `MAX := 100.0`, `REGEN := 2.0`.
    - `var value := 100.0`.
    - `can_spend(c) -> bool`, `spend(c) -> bool` (all or nothing), `tick(delta)`,
      `refill()`.
  - `Vitals` adds `var focus: Focus = null`. Only Teks gets a Focus; `Vitals.refill()` also
    refills focus when it is set.
  - `class_name Cycler extends RefCounted`: `_init(entries: PackedStringArray)`,
    `current() -> String`, `next() -> String`, `index`.
  - `data/heroes.json`:
    - Each hero gets a `puzzle` block per the Global Constraints table, shaped
      `{"sources": {"melee": 1, "lid": 5}, "heavy_block": true, "breaks": ["wood", "cracked"],
      "ignite": "", "reveal": false}`. `ignite` is the source used to ignite, or `""`.
    - `nene` and `teks` get `kit_stats` (values in Tasks 6 and 7).
    - `teks.name` = `"Boy Teks"`.

- [ ] **Step 1: Write failing tests**
  - `test_focus.gd`:
    - `test_starts_full`: value 100.
    - `test_spend_all_or_nothing`: spend(15) leaves 85, and spend(90) is false with value
      still 85.
    - `test_cannot_cast_without_focus`: value 10, so spend(15) is false, the value stays 10
      and is never negative.
    - `test_regen_caps_at_max`: from 99, tick(5.0) gives 100.
    - `test_refill`.
  - `test_cycler.gd`:
    - `test_cycles_in_order_and_wraps` with ["pebble", "seed", "resin", "spark"]: next() ×4
      returns to "pebble".
    - `test_empty_is_safe`: current() returns "".
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** Totoy's kit sets `heavy = true` on heavy and counter hits, and
  `source = "lid"` on the lid.
- [ ] **Step 4: Commit** `feat: hit sources/elements, Teks focus, ammo/spell cycler`

### Task 3: Shared projectile (and lid wall stop)

**Files:**
- Create: `scripts/level/projectile.gd`
- Modify: `scripts/level/kits/totoy_kit.gd` (Lid)
- Test: `tests/unit/test_projectile.gd`

**Interfaces:**
- Produces: `class_name Projectile extends Node3D`.
  - Fields: `var info: HitInfo`, `var dir: Vector3`, `var speed := 20.0`,
    `var max_range := 16.0`, `var radius := 0.2`, `var team := "hero"` and
    `var hits_world := true`.
  - Each physics step it moves `speed*delta`. First it raycasts from the old position to
    the new one on `MASK_WORLD`; on a world hit it stops there, emits `signal spent(at)` and
    frees itself.
  - Hurtboxes: it scans with an `Area3D` sphere (`radius`). Team `"hero"` masks
    `enemy_hit`; team `"enemy"` masks `hero_hit`. On the first Hurtbox whose `owner_node`
    has `take_hit`, it calls it with `info.duplicate_info()`, setting `from_pos` and
    `knock = dir * 3` first, then emits `spent` and frees itself (one target per shot).
  - It frees itself after travelling `max_range`.
  - It gets a small mesh child from the caller (`add_visual(mesh)` helper).
- The lid's outbound and return legs also raycast against `MASK_WORLD` each step. Hitting a
  wall makes the lid start its return at once. The `"switch"` group ping is **removed**;
  switches now take lid hits through their Hurtbox (Task 4).

- [ ] **Step 1: Write failing tests** `test_projectile.gd`. Use a headless scene with a
  `StaticBody3D` wall and a dummy Hurtbox owner that records hits.
  - `test_hits_hurtbox_once`
  - `test_stops_at_wall`: a target behind the wall is never hit.
  - `test_expires_at_range`
  - `test_enemy_team_ignores_enemy_hurtboxes`
- [ ] **Step 2:** Implement, and change the Lid.
- [ ] **Step 3:** Strike the lid-through-walls line in `docs/plan1-followups.md`.
- [ ] **Step 4: Commit** `feat: shared projectile; lid stops at walls`

### Task 4: Puzzle objects and links

**Files:**
- Create:
  - `scripts/core/puzzle_logic.gd`
  - `scripts/level/objects/{switch,plate,gate,barrier,brazier,torch,hidden_platform,trail,extra_pickup,seed_spot}.gd`
- Modify:
  - `scripts/core/level_layout.gd`, `scripts/level/level_builder.gd`, `scripts/level/level.gd`
  - `scripts/level/hero.gd` (interactables and carrying)
  - `scripts/level/lock_on.gd`, `scripts/core/targeting.gd`
- Test: `tests/unit/test_puzzle_logic.gd`, `tests/integration/test_puzzle_objects.gd`

**Interfaces:**
- `LevelLayout.MARKER_TYPES` adds `switch`, `plate`, `gate`, `barrier`, `brazier`, `torch`,
  `hidden`, `trail`, `extra`, `seed_spot` and `nest` (`nest` is used by Task 10).
  `LevelLayout` adds `var extras_required := true`, read from the level JSON key
  `extras_required`.
- **Marker fields** (all optional except noted):

  | Marker | Fields |
  |---|---|
  | switch | `hold` s (0 = latch; default 0), `accepts` (sources; default all five), `style` (`"post"` \| `"rope"`) |
  | plate | `stand` (bool, any hero standing counts; default false), `block` (id of the intended block) |
  | gate | `mode` (`"all"` \| `"any"`; default all). Sources are the `links` whose second entry is this gate |
  | barrier | `material` (`"wood"` \| `"cracked"`, required) |
  | brazier | `lit` (bool, default false) |
  | torch | `lit` (bool, default false) |
  | hidden | `cells` (required: [[col, row], …] of void cells), `h` (default 0), `trail` (bool) |
  | trail | `points` (required: [[col, row], …]) |
  | extra | `hero` (required), `reward` (free dict, kept for Plan 3), `hidden` (bool: only shows when revealed) |
  | seed_spot | `top` (levels climbed by the vine it grows; required) |

- **Sources:** switch, plate, brazier, seed_spot and nest all expose `signal active_changed(on: bool)`
  and `is_active() -> bool`.
  - The `Gate` gets its sources from `Level` by walking `layout.links`.
  - A gate opens (slides down 3 m over 0.4 s and drops its collision) when `PuzzleLogic`
    says so.
  - It closes again only when its sources go inactive **and** no hero/enemy capsule overlaps
    its cell.
- `class_name PuzzleLogic extends RefCounted` (pure):
  - `static func gate_open(mode: String, states: Array[bool]) -> bool`: an empty list is
    false.
  - `static func switch_tick(active: bool, t_left: float, delta: float, hold: float) -> Array`:
    returns `[active, t_left]`; hold 0 latches.
  - `static func plate_pressed(stand: bool, hero_on: bool, block_weights: Array) -> bool`:
    any block (light or heavy) presses it, and so does the hero when `stand` is set.
  - `static func accepts(accepts: Array, source: String) -> bool`.
- **Object behaviour.** Each object is built by `LevelBuilder._make_object` and owns a
  `Hurtbox` (team `"enemy"`, `owner_node = self`) where noted:
  - **Switch** (Hurtbox): `take_hit(info)` activates it when `PuzzleLogic.accepts` agrees.
    It is in group `"lockable"`, with `lock_point()`, `is_alive()` → true and
    `is_object() -> true`.
  - **Plate**: an Area3D that counts `Hero` and `PushableBlock` bodies on it.
  - **Gate**: a StaticBody3D, a wall-sized box on `world` and `camera_block`.
  - **Barrier** (StaticBody3D + Hurtbox):
    - Wood breaks on `heavy` melee, or on element `spark`, or on element `gust`.
    - Cracked breaks only on `heavy` melee **from a hero whose `puzzle.breaks` has
      "cracked"**. The barrier asks `hero.puzzle_can("breaks", "cracked")`.
    - Breaking hides it and drops its collision. It is also a source, active once broken.
  - **Brazier** (Hurtbox): `light()` happens on element `spark`, or when a lit `Torch`
    enters its Area3D (1.2 m). A lit brazier has a flame mesh and an OmniLight3D (range 6),
    is in group `"light_source"`, and lights an unlit torch that touches it.
  - **Torch**: an Area3D in group `"interactable"`.
    - `interact(hero)` picks it up: it is parented to the hero's hand, and `hero.carrying`
      is set to it.
    - Interacting again drops it at the hero's feet, as do a dodge, damage and the start of
      a ladder or ledge climb.
    - While carried, `hero` does not forward light, heavy, guard, aim or skill to the kit.
  - **HiddenPlatform**:
    - One floor-sized slab per cell at `h`, in group `"hidden"`, with `reveal(seconds)`.
    - Unrevealed, it is drawn at alpha 0.35 when `trail` is set and invisible otherwise.
    - Collision is on when `trail` is set, or while revealed. Revealed, it is fully drawn.
    - A revealed platform stays solid for the reveal time plus **2 s** after the reveal ends
      while the hero stands on it.
  - **Trail**: wisps at each point (small emissive spheres bobbing 0.2 m), always visible.
    Decoration only.
  - **ExtraPickup**: an Area3D in group `"interactable"`, coloured as its hero.
    - It is collectable only by `hero.hero_id == hero`. Other heroes see it greyed, and the
      prompt reads "Only <Name>".
    - With `hidden` set, it is in group `"hidden"` and is invisible and uncollectable until
      revealed.
    - Collecting it calls `Level.collect_extra(marker_id)`, which records it in
      `Level.found_extras: PackedStringArray` and shows a toast.
  - **SeedSpot** (Hurtbox): an element `seed` hit grows a vine, which is a `Ladder` (Plan 1
    class) with `setup(base, base + top)` from that cell. It is also a source.
- **Hero** changes:
  - `var carrying: Node3D = null`.
  - `func puzzle_can(key: String, value: String) -> bool` reads `heroes.json`
    `puzzle`.
  - `interact_target` also picks up the nearest `"interactable"` area overlapping the hero's
    interact sensor when no block is in front.
  - An interact press calls `interact_target.interact(self)` when it has the method.
  - The HUD and touch prompt use `interact_target.prompt()` when present.
- **Lock-on:** `Targeting.pick` adds `OBJECT_PENALTY := 0.4` to the score of candidates with
  `object: true`, so enemies win ties. `LockOn._candidates` sets `object` from
  `is_object()`.

- [ ] **Step 1: Write failing tests**
  - `test_puzzle_logic.gd`:
    - `test_gate_all_and_any`
    - `test_gate_empty_sources_closed`
    - `test_switch_latch`: hold 0 stays active.
    - `test_switch_hold_expires`: hold 3, after ticks totalling 3.01 it is inactive.
    - `test_plate_block_or_stand`: stand false with only the hero on it is false; a light
      block on it is true.
    - `test_accepts_rope_only_shot`
  - `test_puzzle_objects.gd` (integration, on `dev-puzzles`):
    - `test_switch_hit_opens_linked_gate`
    - `test_rope_ignores_melee`
    - `test_gate_waits_for_hero_to_clear`: timed switch hold 0.2, hero standing in the gate
      cell, then wait 0.5 s. The gate is still open until the hero moves off.
    - `test_wood_barrier_spark_breaks`
    - `test_cracked_barrier_needs_totoy_heavy`
    - `test_torch_lights_brazier`
    - `test_hidden_platform_reveal_solidity`
    - `test_extra_only_for_its_hero`
    - `test_seed_grows_vine_ladder`
    - `test_lockon_prefers_enemy_over_switch` (unit, in `test_targeting.gd`)
- [ ] **Step 2:** Implement `PuzzleLogic`, the objects, the builder cases and
  `Level._wire_puzzles()`.
- [ ] **Step 3: Commit** `feat: puzzle objects, links and hero interactables`

### Task 5: Puzzle solver in the validator

**Files:**
- Create: `scripts/core/puzzle_solver.gd`
- Modify: `scripts/core/layout_validator.gd`
- Test: `tests/unit/test_puzzle_solver.gd`, plus additions to `tests/unit/test_layout_validator.gd`

**Interfaces:**
- `class_name PuzzleSolver extends RefCounted` (pure).
  - `static func solve(l: LevelLayout, puzzle: Dictionary) -> Dictionary` returns
    `{"reached": Dictionary[Vector2i, true], "active": Dictionary[id, true]}`. `puzzle` is
    a hero's `heroes.json` puzzle block.
  - Fixpoint loop:
    1. Compute `reached` = `LayoutValidator.reachable`. Treat closed gate cells and
       unbroken barrier cells as **not walkable**. Treat `hidden` cells as walkable at `h`
       when `trail` is set or `puzzle.reveal`. Ladders grown by an active seed_spot count
       as ladders.
    2. Activate sources:
       - **switch:** some reached cell is within `range` of the switch cell, for a source
         in both `puzzle.sources` and the switch's `accepts`. Distance is Euclidean in
         cells, between centres.
       - **plate:** the plate cell is reached, and either `stand` is set or its `block`'s
         cell is reached, the block is `light` or `puzzle.heavy_block`.
       - **brazier:** either `puzzle.ignite` names a source in range, or the brazier is
         adjacent to a reached cell, a torch marker's cell is reached, and some torch or
         brazier with `lit: true`, or an active brazier, is reached.
       - **seed_spot:** some reached cell is within `shot` range and `puzzle.sources` has
         `shot`. This means Nene only.
       - **nest:** adjacent to a reached cell.
    3. Open gates per `mode`. Clear a barrier when it is adjacent to a reached cell and its
       material is in `puzzle.breaks`. Wood also clears when `puzzle.ignite` is set and in
       range.
    4. Repeat until nothing changes.
  - `static func collectable(l, puzzle, extra: Dictionary, solved: Dictionary) -> bool`:
    the extra's cell is reached, and either it isn't `hidden` or `puzzle.reveal` is set.
- `LayoutValidator.validate(l)` adds, for each hero in `Roster.HERO_IDS` with
  `Db.hero_def(id).puzzle`:
  - `"exit unreachable for <hero>: '<id>' at [c, r]"` when no exit is reached.
  - When `l.extras_required` is set:
    - `"no extra for <hero>"`.
    - `"extra '<id>' not collectable by <hero>"` for its own hero.
    - `"extra '<id>' for <hero> is also collectable by <other>"`.
  - The Plan 1 hero-agnostic exit check stays.
  - Link checks: the second entry of each link must be a `gate`, and the first must be a
    source type (`switch`, `plate`, `brazier`, `seed_spot`, `nest`, `barrier`).

- [ ] **Step 1: Write failing tests** `test_puzzle_solver.gd`. Use small inline layouts built
  with `LevelLayout.parse({...})` and the three `heroes.json` puzzle blocks.
  - `test_switch_by_each_hero`: a switch 4 cells across a pit, linked to the exit gate.
    Totoy (lid 5), Nene (shot 8) and Teks (spell 5) all solve it.
  - `test_far_switch_only_nene`: 7 cells, so only Nene.
  - `test_heavy_block_plate_only_totoy`
  - `test_block_behind_gate_does_not_count`
  - `test_cracked_wall_only_totoy`
  - `test_wood_barrier_all_heroes`
  - `test_torch_brazier_for_totoy`: a lit torch is reachable.
  - `test_hidden_path_teks_only_without_trail`
  - `test_hidden_path_with_trail_all`
  - `test_seed_vine_only_nene`
  - `test_two_step_chain`: a plate opens gate A, and behind it a switch opens gate B to
    the exit.
  - `test_validator_reports_extra_shared`
  - `test_validator_link_target_must_be_gate`
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** `dev-room.json` sets `"extras_required": false`, because it is Plan 1's
  movement room and keeps its tests.
- [ ] **Step 4: Commit** `feat: per-hero puzzle solver and extras check in the validator`

### Task 6: Nene's kit

**Files:**
- Create: `scripts/level/kits/nene_kit.gd`
- Modify:
  - `scripts/level/hero.gd` (`_make_kit` picks by `kit`; aim move speed)
  - `scripts/level/follow_camera.gd` (aim mode)
  - `data/heroes.json` (nene `kit_stats`)
- Test: `tests/integration/test_hero_kits.gd`

**Interfaces:**
- `class_name NeneKit extends HeroKit`.
  - `var ammo := Cycler.new(["pebble", "seed", "resin", "spark"])`.
  - `is_aiming() -> bool`, `current_ammo() -> String`.
- `FollowCamera`:
  - `var aim := false`. While set, distance lerps to **2.2 m** with a **0.6 m** right
    shoulder offset over 0.15 s.
  - Recenter is suppressed, and the camera yaw drives the hero's facing.
- Hero: while `kit.is_aiming()` (kits without it count as false), walk speed is ×**0.5**
  and the hero faces the camera yaw.
- **`kit_stats.nene`:**
  - Jab: `jab_damage` 6, `jab_stagger` 4, `jab_time` 0.25.
  - Kick: `kick_damage` 8, `kick_stagger` 15, `kick_time` 0.4.
  - Spin kick: `spin_damage` 10, `spin_stagger` 30, `spin_knock` 6, `spin_time` 0.55,
    `heavy_cost` 20.
  - Shots: `shot_speed` 30, `shot_range` 16, `shot_cooldown` 0.35, `pebble_damage` 8,
    `pebble_stagger` 6, `seed_damage` 4, `resin_damage` 2, `resin_slow` 0.4,
    `resin_time` 3.0, `spark_damage` 6.
  - `dodge_cost` 25.
- **Controls:**
  - **Light** while not aiming: a jab → jab → kick chain (`ComboChain`).
  - **Heavy:** a spin kick hitting all around (radius 1.6 m) for 20 stamina.
  - **Guard/Aim held** (`aim(true)`): aim mode. Light then fires the current ammo.
  - **Guard/Aim tap** (< 0.2 s, `PressClassifier`): a quick shot at the lock target, or
    straight ahead.
  - **Skill:** next ammo, shown on the HUD.
- **Shot direction:**
  - When locked, the shot goes to the target's `lock_point()`.
  - In aim mode without a lock, it goes along the camera's forward. It snaps to a
    `"lockable"` within **5°** and 16 m.
- **Shots:**
  - Every shot is a `Projectile` with `source = "shot"` and `element = ammo`.
  - Resin sets `info.slow = resin_slow` for `resin_time`. An enemy hit with `slow > 0`
    moves at ×slow for that time (Task 8 adds `Enemy.apply_slow`).
- `on_hit` returns `"none"`: Nene can't block.

- [ ] **Step 1: Write failing tests** in `test_hero_kits.gd`. Load the level with
  `--hero=nene`.
  - `test_nene_gets_nene_kit`
  - `test_light_chain_three_steps`
  - `test_quick_shot_spawns_projectile_with_ammo_element`
  - `test_skill_cycles_ammo`
  - `test_aim_slows_walk`
  - `test_heavy_costs_20_stamina`
- [ ] **Step 2:** Implement. Figure props: a Y-shaped slingshot from three thin boxes in her
  right hand, and a red pouch on her hip.
- [ ] **Step 3: Commit** `feat: Nene kit — jab/kick, slingshot aim, ammo cycle`

### Task 7: Boy Teks's kit

**Files:**
- Create: `scripts/level/kits/teks_kit.gd`
- Modify: `scripts/level/hero.gd` (Teks gets `vitals.focus`; focus ticks), `data/heroes.json`
- Test: `tests/integration/test_hero_kits.gd`

**Interfaces:**
- `class_name TeksKit extends HeroKit`.
  - `var spells := Cycler.new(["reveal", "spark", "gust", "ward"])`.
  - `current_spell() -> String`, `ward_active() -> bool`, `is_aiming() -> bool` (spark aim).
- **`kit_stats.teks`:**
  - Cards: `card_damage` 7, `card_stagger` 5, `card_speed` 20, `card_range` 4,
    `card_time` 0.3, `fan_count` 5, `fan_deg` 30, `heavy_cost` 20.
  - Reveal: `reveal_cost` 20, `reveal_time` 10, `reveal_radius` 8.
  - Spark: `spark_cost` 15, `spark_damage` 14, `spark_speed` 16, `spark_range` 10.
  - Gust: `gust_cost` 15, `gust_range` 4, `gust_deg` 60, `gust_knock` 8.
  - Ward: `ward_cost` 25, `ward_time` 3.
  - `dodge_cost` 25.
- **Controls:**
  - **Light:** card → card → a 3-card fan, as a `ComboChain`. Cards are `Projectile` with
    `source = "card"`.
  - **Heavy:** a fan of 5 cards for 20 stamina.
  - **Guard/Aim** casts the current spell:
    - **Reveal** (on press): every `"hidden"` node within 8 m gets `reveal(10)`, and every
      enemy within 8 m gets `reveal(10)`. Enemies show their state label and wisps become
      visible (Task 9).
    - **Spark:** a tap fires at the lock target or straight ahead; a hold aims like Nene
      and fires on release. It is a `Projectile` with `source = "spell"` and
      `element = "spark"`.
    - **Gust** (on press): every enemy Hurtbox and light `PushableBlock` in a 60° cone out
      to 4 m. Enemies get a `HitInfo` with element `gust`, damage 0 and knock 8. A light
      block gets `try_push(axis toward it from the hero, false, layout)`. Gust doesn't move
      heavy blocks.
    - **Ward** (on press): a translucent purple sphere for 3 s. `on_hit` returns `"block"`
      while it is up, and the spell costs no stamina.
  - **Skill:** next spell.
  - With too little focus, nothing is cast, no focus is spent, and the kit emits
    `signal focus_short`. The HUD flashes the focus bar.
- **Focus:** `Hero.setup` gives Teks `vitals.focus = Focus.new()`, and `Hero` ticks it each
  physics step. `Level` refills it at checkpoints and on respawn, through `Vitals.refill`.

- [ ] **Step 1: Write failing tests** in `test_hero_kits.gd`:
  - `test_teks_has_focus_others_dont`
  - `test_card_chain_and_fan`
  - `test_reveal_calls_hidden_nodes`
  - `test_spark_spends_15_and_spawns_spark_projectile`
  - `test_gust_pushes_light_block_not_heavy`
  - `test_ward_blocks_hit`
  - `test_no_focus_no_cast`
- [ ] **Step 2:** Implement. Props: a card fan in his hand (three thin quads) and a purple
  cape slab on his back. The TEKS cap brim is a red disc.
- [ ] **Step 3: Commit** `feat: Boy Teks kit — cards, reveal/spark/gust/ward on focus`

### Task 8: Enemy base for the roster, plus navmesh

**Files:**
- Modify:
  - `scripts/level/enemies/enemy.gd`, `scripts/core/enemy_brain.gd`
  - `scripts/level/level_builder.gd` (navmesh), `scripts/level/level.gd` (spawn by brain)
  - `data/enemies.json`
- Test: `tests/unit/test_enemy_brain.gd`, `tests/integration/test_enemy_roster.gd`

**Interfaces:**
- **`data/enemies.json`:**
  - Every entry gains `brain` (`"melee"` | `"flier"` | `"ranged"`).
  - Optional keys: `lunge_speed` (default 10), `swing_radius` (default 1.0),
    `swing_arc` (deg, default 90), `scale` (default 1), `combo` (swings per attack,
    default 1), `hover` (m), `keep_dist` (m), `orb_speed`, `hides` (bool).
  - New entries:
    - `root_husk`: hp 80, speed 1.6, aggro 9, attack_range 2.4, windup 1.2, recover 1.5,
      damage_q 4, poise 60, lunge_speed 2, swing_radius 2.6, swing_arc 140.
    - `root_husk_elite`: hp 220, speed 1.8, aggro 10, attack_range 3.0, windup 1.0,
      recover 1.4, damage_q 5, poise 120, lunge_speed 2, swing_radius 3.2, swing_arc 160,
      scale 1.6, combo 2.
    - `shadow_bat`: brain flier, hp 10, speed 6, aggro 12, attack_range 6, windup 0.5,
      recover 1.2, damage_q 1, poise 1, hover 2.5.
    - `lantern_wisp`: brain ranged, hp 20, speed 2.5, aggro 14, attack_range 12,
      keep_dist 7, windup 0.8, recover 2.0, damage_q 2, poise 10, orb_speed 7, hides true.
  - `forest_imp` gains `brain: "melee"`.
- **Melee swing:** the attack's hitbox is a box `swing_radius` deep, sized to the arc and
  centred in front.
  - With `combo` 2, the enemy goes straight from attack back to windup once, at half the
    wind-up time. That second tell is also flashed.
  - `EnemyBrain.decide` gains a `combo_left: int` parameter, defaulting to 0 so Plan 1
    tests keep compiling. In `"attack"`, when `state_time >= ATTACK_TIME` and
    `combo_left > 0`, it returns `"windup"`.
- **`Enemy`:**
  - Applies `scale`.
  - `apply_slow(mult, seconds)`.
  - `reveal(seconds)` shows the state label.
  - `take_hit` honours `info.slow`.
  - Gust: element `gust` knocks back with no damage and staggers fliers.
- **Navmesh:**
  - `LevelBuilder.build` adds a `NavigationRegion3D` named `"Nav"`. It is baked
    synchronously from the static world bodies after geometry, with `agent_radius` 0.4,
    `agent_height` 1.2, `cell_size` 0.25 and `agent_max_climb` 0.5.
  - Melee `Enemy` chases through a `NavigationAgent3D`. It falls back to a straight line
    when the path is empty, the map isn't ready yet, or the target is within 2 m.
- **Spawning:** `Level._spawn_enemies` picks the class by `brain`: `Enemy` (melee), `Bat`
  (flier) or `Wisp` (ranged), from Task 9. It looks the kind up first. An unknown kind
  warns and uses `forest_imp`.

- [ ] **Step 1: Write failing tests**
  - `test_enemy_brain.gd`:
    - `test_combo_rewinds_once`
    - `test_combo_zero_recover`, which is the Plan 1 behaviour.
  - `test_enemy_roster.gd` (on `dev-enemies`):
    - `test_husk_swing_hits_wide`: a hero 2.4 m away at 60° off-axis is hit.
    - `test_elite_scaled_and_two_tells`
    - `test_resin_slows`
    - `test_nav_region_baked`: `Nav` has a non-empty navmesh polygon count.
    - `test_imp_paths_around_wall`: the imp is behind an L-wall, and after 3 s it is
      ends within 3 m of the hero.
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: data-driven melee roster (husk, elite), navmesh chase`

### Task 9: Shadow bat and lantern wisp

**Files:**
- Create:
  - `scripts/core/flier_brain.gd`, `scripts/core/ranged_brain.gd`
  - `scripts/level/enemies/bat.gd`, `scripts/level/enemies/wisp.gd`
- Test: `tests/unit/test_flier_brain.gd`, `tests/unit/test_ranged_brain.gd`, additions to
  `tests/integration/test_enemy_roster.gd`

**Interfaces:**
- **`FlierBrain.decide(state, dist, state_time, def, can_see) -> String`**:
  - States: `idle` → `circle`, when in aggro and visible.
  - `circle` → `windup` after **1.5 s** in range.
  - `windup` → `dive` after `windup`.
  - `dive` → `recover` after **0.6 s**.
  - `recover` → `circle` after `recover`.
  - `stagger` (0.6 s) → `recover`.
  - `dead` stays dead.
- **`Bat extends Enemy`:**
  - No gravity. It hovers at `hover` m above the floor under it, and circles at 4 m radius
    around the target.
  - Wind-up: a screech label `!` plus two white flashes, facing locked.
  - Dive: a straight line at 12 m/s toward the target's position as it was at dive start,
    with the hitbox on.
  - Gust and any staggering hit knock it out of a dive.
  - It is in group `"lockable"`, and its `lock_point` is its body.
- **`RangedBrain`:**
  - `decide(state, dist, state_time, def, can_see) -> String`:
    - `idle` → `drift`, when in aggro.
    - `drift` keeps between `keep_dist` ±1. It goes to `windup` when in `attack_range`,
      visible, and 1.0 s has passed in drift.
    - `windup` → `cast` after `windup`. `cast` (0.2 s) fires the orb, then → `recover`.
    - `recover` → `drift` after `recover`.
    - `stagger` (0.6 s) → `drift`.
  - `static func windup_visible() -> bool` returns true.
  - `static func is_lit(near_light: bool, spark_t: float, reveal_t: float) -> bool`.
- **`Wisp extends Enemy`:**
  - It floats at 1.6 m.
  - With `hides` set it is hidden by default: alpha **0.12**, out of group `"lockable"`,
    and hits still land.
  - It is lit while within 4 m of a `"light_source"` node, for 5 s after an element
    `spark` hit, or while revealed. Lit, it is fully drawn and joins `"lockable"`.
  - Its wind-up always shows a bright glow and grows to scale 1.4, even when hidden.
  - Orb: a `Projectile` (team `"enemy"`, `source = "spell"`, speed `orb_speed`, range 14,
    `damage_q` 2). It is blockable by Totoy's lid, since `from_pos` is set.

- [ ] **Step 1: Write failing tests**
  - Brain units:
    - `test_flier_cycle`, `test_flier_stagger_to_recover`
    - `test_ranged_keeps_distance` (decide drift until in range)
    - `test_ranged_windup_always_visible`
    - `test_is_lit_sources`
  - Integration:
    - `test_bat_dives_and_recovers`
    - `test_gust_cancels_bat_dive`
    - `test_wisp_hidden_until_spark`
    - `test_wisp_orb_blocked_by_lid`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: shadow bats and lantern wisps`

### Task 10: Spirit nest mini-boss

**Files:**
- Create: `scripts/core/nest_rules.gd`, `scripts/level/enemies/spirit_nest.gd`
- Modify: `scripts/level/level.gd`, `scripts/level/level_builder.gd`
- Test: `tests/unit/test_nest_rules.gd`, additions to `tests/integration/test_enemy_roster.gd`

**Interfaces:**
- `nest` marker fields:
  - `waves`, required: an array of arrays of enemy kinds, e.g.
    `[["forest_imp", "forest_imp"], ["shadow_bat", "shadow_bat", "shadow_bat"], ["root_husk", "forest_imp"]]`.
  - `hp` (default 150) and `open_time` s (default 6).
- **`NestRules`** (pure):
  - `var wave := 0`, `var phase := "closed"`. Phases: `"spawning"` | `"closed"` |
    `"open"` | `"dead"`.
  - `start()` → spawning wave 0.
  - `on_wave_cleared()` → open, for `open_time`.
  - `tick(delta)` → when open time runs out: the next wave, cycling the last wave forever
    once all are used.
  - `on_damage(hp_left)` → dead at 0.
  - `can_take_damage() -> bool` is true only while open.
  - `spawn_list() -> Array` is the current wave.
- **`SpiritNest`:**
  - A StaticBody3D with a Hurtbox: a dark purple dome 2.5 m across, with three glowing
    "eye" spheres.
  - It is in `"lockable"` (with `is_weak_exposed()` → true while open) and is a gate source,
    active when dead.
  - It starts when the hero comes within **8 m**.
  - Before each spawn it pulses for **1.0 s**: emissive ramps up and a ring grows. That is
    the tell.
  - Spawned enemies appear on the ring at radius 3. `Level.spawn_enemy(kind, pos) -> Enemy`
    is a new public helper, shared with `_spawn_enemies`.
  - While closed, hits play a "clink" flash and deal 0.
  - Death sinks the dome, frees the remaining spawned enemies with their death animation,
    and emits `active_changed(true)`.

- [ ] **Step 1: Write failing tests**
  - `test_nest_rules.gd`:
    - `test_cycle_spawning_closed_open`
    - `test_damage_only_when_open`
    - `test_last_wave_repeats`
    - `test_dead_is_final`
  - Integration:
    - `test_nest_spawns_wave_and_opens_after_clear`: kill the spawned enemies through
      `take_hit`.
    - `test_nest_death_opens_linked_gate`
- [ ] **Step 2:** Implement.
- [ ] **Step 3: Commit** `feat: spirit nest mini-boss`

### Task 11: Dev levels for puzzles and enemies

**Files:**
- Create: `data/levels/dev-puzzles.json`, `data/levels/dev-enemies.json`
- Modify: `tools/smoke.sh`, `tests/integration/test_level_flow.gd`

**Interfaces:**
- **`dev-puzzles`** (validates clean, `extras_required` true) has one room per verb on a
  main path: start → switch gate → plate gate → wood barrier → brazier gate → hidden path
  with trail → exit. It contains:
  - A switch across a 4-cell pit (lid, shot or spell).
  - A plate with `block` set to a light block 3 cells away.
  - A wood barrier.
  - A brazier linked to a gate, with a lit torch 4 cells away and a lit brazier at the
    start.
  - A hidden path with `trail`.
  - A two-step chain: a plate with a light block opens gate A, and behind A a switch with
    `hold` 4 opens gate B 5 cells further on.
  - **Extras:**
    - Totoy: a cracked wall in front of an alcove with an extra.
    - Nene: a `rope`-style switch 7 cells up a cliff opens a cage gate, and a seed spot
      grows a vine to a ledge with a second Nene extra.
    - Teks: a hidden extra on a hidden path without trail.
- **`dev-enemies`** has four arenas joined by corridors, with a checkpoint before each:
  - 3 imps around an L-wall (navmesh).
  - 2 husks + 1 elite.
  - 3 bats + 2 wisps, with an unlit brazier and a torch in the arena.
  - A spirit nest whose death opens the exit gate.

  Set `extras_required` false, with a `notes` line saying it is a combat room.
- **`tools/smoke.sh` SCENES** has 9 entries: `dev-room`, `dev-puzzles` and `dev-enemies`,
  each with `--hero=totoy`, `nene` and `teks`.
- `test_level_flow.gd` adds `test_dev_levels_validate`: all three dev levels return 0
  validator errors.

- [ ] **Step 1:** Author both layouts. Hand-check each one against the solver rules from
  Task 5, and write the per-hero path as a `notes` string.
- [ ] **Step 2:** Update smoke and add the validation test.
- [ ] **Step 3: Commit** `feat: dev-puzzles and dev-enemies levels`

### Task 12: HUD and touch for three heroes

**Files:**
- Modify: `scripts/ui/hud3d.gd`, `scripts/ui/touch_controls3d.gd`, `scripts/level/level.gd`
- Also modify: `scripts/game/main.gd`, `scripts/ui/pause_menu.gd`
- Test: additions to `tests/integration/test_hero_kits.gd`

**Interfaces:**
- **HUD:**
  - **Focus bar** (Teks only): purple `#6b3fa0`, under the stamina ring. It flashes white
    twice on `focus_short`.
  - **Tool chip** at bottom left of the hearts: Nene shows the current ammo name, Teks the
    current spell and its cost. Totoy shows "Lid" greyed while the lid is out.
  - **Extra toast:** "Found: <hero> extra" for 2 s.
  - The prompt uses `interact_target.prompt()`, falling back to "Push" or "Use".
  - The cast or aim reticle is a centre cross while aiming.
- **Dev picker** (so the phone can reach the new rooms until Plan 3's lobby):
  - `main.gd` shows a minimal picker when no `--level` was given on the command line.
  - It has 3 hero buttons and 3 level buttons (dev-room, dev-puzzles, dev-enemies) plus
    Play, built with `ui_kit.gd`.
  - Pause → "Restart level" is unchanged. Add a "Back to picker" entry to the pause menu.
- **Touch:**
  - The Guard/Aim button is labelled per hero: Totoy "Guard", Nene "Aim", Teks "Cast".
    Skill is labelled "Lid", "Ammo" or "Spell".
  - Holding Aim on touch works with the Attack button (fire), as on keyboard.
  - Both take their labels from `Hero.kit.button_labels() -> Dictionary`, a new `HeroKit`
    virtual whose default is `{"guard": "Guard", "skill": "Skill"}`.

- [ ] **Step 1: Write failing tests**
  - `test_button_labels_per_hero`
  - `test_hud_tool_chip_text` (expose `HUD3D.tool_text() -> String`)
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** In `docs/plan1-followups.md`, strike what Plan 2 closed and add any new
  deferred minors.
- [ ] **Step 4: Commit** `feat: HUD and touch labels for Nene and Teks`

### Task 13: Verification and alpha release (only when the owner asks)

- [ ] **Step 1:** `--import`, then GUT. Everything passes, except the 4 Plan 3 tests parked as
  pending.
- [ ] **Step 2:** `tools/smoke.sh`: all 9 entries are ok.
- [ ] **Step 3:** Desktop play of `dev-puzzles` with each hero and of `dev-enemies` with
  Totoy, with screenshots. Fix what turns up.
- [ ] **Step 4:** On the owner's word only:
  - Bump `export_presets.cfg` to `0.2.0-alpha.2`, code 3.
  - Push `habulan-3d` and tag `v0.2.0-alpha.2`.
  - The release workflow puts the APK on GitHub Releases.

## Deferred to later plans

- Totoy's "brace" mechanism (1-D Root Gate) and Nene's moving targets → Plan 4 level
  content.
- The Spirit Lantern quick item → Plan 4. It reuses `reveal(seconds)` on `"hidden"` nodes.
- Saving found extras and giving rewards → Plan 3.
