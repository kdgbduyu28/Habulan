# Habulan 3D — Plan 1: Foundation (movement + combat prototype) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the 2D run-and-gun with a playable 3D dev room. Totoy moves, jumps,
climbs ledges and ladders, pushes blocks and crawls through gaps. A follow camera that never
clips through walls tracks him. He locks on, fights forest imps with arnis strikes, blocks
and counters with the lid, throws the lid, and dodges. Hearts, stamina, checkpoints and
respawn all work, with touch, keyboard and gamepad. The level is built from a data layout.

**Architecture:** Pure rule classes in `scripts/core/` (RefCounted, GUT-tested) decide every
number: layout parsing and validation, motion and camera math, targeting, combat rules,
vitals, combo timing and enemy decisions. Scene code in `scripts/level/` (3D physics) reads
`data/*.json` and calls them. `LevelBuilder` turns a `LevelLayout` into a Node3D tree.
Primitive placeholder pieces and capsule figures use a toon shader and an outline pass. Real
art arrives in Plan 5 behind the same `Kit` / figure interfaces.

**Tech Stack:** Godot 4.7.2, GDScript, Compatibility renderer (WebGL 2), GUT.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md` (read it first;
the design bible PDF is `docs/concept/HABULAN_RPG_Design_Bible.pdf`).

## Roadmap: the spec is split into six plans

Each plan leaves the game runnable. Only Plan 1 is written out below. Each later plan is
written when the previous one is done, from the spec plus what was learned.

| Plan | Delivers | Bible milestone | Needs the SSD? |
|---|---|---|---|
| **1 Foundation** (this) | 3D project, layout → level builder, toon placeholders, hero controller, camera, lock-on, Totoy kit, forest imp, hearts/stamina, checkpoints, touch | 1–2 | no |
| 2 Heroes, puzzles, enemies | Nene and Boy Teks kits, puzzle objects (switch, plate, gate, light/heavy block, barrier, brazier, torch, reveal marks, lantern trail), the verb-table solvability check in the validator, hero-only extras, the World 1 enemy roster plus elite and spirit nest, navmesh | 3 | no |
| 3 RPG + lobby | save v3, shared level/XP, gold and materials, Tao's fixed upgrades, charms, Ermitanyo's journal and quests, 3D campfire lobby (placeholder figures), world map and level cards with hero-extra slots, pause, resume at checkpoint, settings and accessibility, full HUD | 5 | no |
| 4 World 1 content | the six World 1 layouts (heightmap outdoors), NPCs and dialogue, side quests, Spirit Lantern and replay routes, secrets, the Aswang boss | 4 | no |
| 5 Art pipeline | Blender install (owner's OK), CC0 environment and animation packs, Blender scripts for Totoy/Nene/Teks/Aswang/Ermitanyo/Tao, retargeted animations, swap placeholders | — | **yes** |
| 6 Verify + ship v0.2.0 | phone performance, the 25 MiB file cap, full smoke and GUT runs, web deploy, APK tag v0.2.0, portfolio page | 8 (part) | yes (builds) |

## Global Constraints

- **Engine and display:**
  - Godot **4.7.2**, `gl_compatibility` on desktop and mobile; single-threaded web export.
  - Base **1280×720**, stretch `canvas_items` with aspect `expand`; Android orientation landscape
    (`display/window/handheld/orientation=0`).
- **Owner's working rule:**
  - Write code and tests, but **do not run Godot, GUT, smoke or exports per task**. All running
    is batched into Task 15, which runs only when the owner asks.
  - Never claim anything works before Task 15. Every "verify" note in a task means "reviewer
    reads it". Nothing is executed.
- **Commits:** follow the owner's call at execution start (last run: one local commit per task,
  never pushed). Never push or deploy in this plan.
- **Hero ids:** `totoy`, `nene`, `teks`. Only Totoy's kit exists in Plan 1. Selecting `nene` or
  `teks` falls back to Totoy's kit with a `push_warning`.
- **Units:** 1 Godot unit = 1 m. The layout cell is **2.0 m**; one height level is **1.0 m**.
- **Player health:**
  - Health is counted in **quarters**: 1 heart = 4 quarters, and the start is 3 hearts =
    **12 quarters**.
  - Damage taken is multiplied per hero: totoy **0.75**, teks **1.0**, nene **1.25**. Round
    up, minimum 1 quarter.
- **Stamina:** max **100**; regen **40/s** after **0.8 s** without spending.
  - Costs: dodge **25**, heavy attack **20**, shield bash **15**.
  - A blocked hit costs **10**; a timed block costs 0.
- **Enemy HP** uses plain integers, separate from player quarters.
- **Physics layers (3D):** 1 `world`, 2 `hero`, 3 `enemy`, 4 `hero_hit`, 5 `enemy_hit`,
  6 `interact`, 7 `camera_block`.
- **Input actions** (bible §3 plus Skill):

  | Action | Keyboard / mouse | Gamepad |
  |---|---|---|
  | `move_*` (`move_forward`, `move_back`, `move_left`, `move_right`) | WASD | left stick |
  | `cam_*` (`cam_left`, `cam_right`, `cam_up`, `cam_down`) | mouse | right stick |
  | `interact` | E | A |
  | `jump` | Space | B |
  | `attack_light` | left mouse | X |
  | `attack_heavy` | right mouse | Y |
  | `guard` | Q | LB |
  | `dodge` | Left Shift | RB |
  | `lock_on` | Tab | R3 |
  | `lock_next` | mouse wheel | d-pad right |
  | `aim` | F | LT |
  | `skill` | R | RT |
  | `quick_1` … `quick_4` | 1–4 | d-pad up / left / down |
  | `pause` | Esc | Start |

- **Originality:** no names, art, sounds or layouts from Zelda or any other game. Placeholder
  colours: Totoy red `#c8372d`, Nene gold `#e0a526`, Teks purple `#6b3fa0`, forest imp green
  `#4f7a3a`, night palette floor `#3b4a3f`, wall `#2c3340`.
- **Saving in Plan 1:** in-memory only. The save rewrite (v3) is Plan 3. Don't touch
  `save_game.gd` beyond keeping it parsing.

## Review Focus

1. **Camera behind a wall or in a narrow corridor:** the camera pulls in and never shows the
   inside of geometry. The hero is never hidden behind a wall for more than a moment. Test:
   Task 8 `test_camera_rig.gd::test_spring_length_clamps_to_hit`, plus the corridor in
   `dev-room`.
2. **Lock-on with nothing valid** (all enemies behind, too far or dead): pressing lock-on
   recenters the camera behind the hero and locks nothing. It never locks a dead or hidden
   enemy, and cycling with one target is a no-op. Test: Task 9
   `test_targeting.gd::test_no_candidates_returns_minus_one`,
   `::test_dead_and_far_are_ignored`, `::test_cycle_single_target_stays`.
3. **Falling out of the world** (off a ledge into the void): the hero loses exactly 1 heart and
   reappears on the last safe ground, not at the level start. They never fall forever and never
   respawn inside a wall. Test: Task 13
   `test_level_flow.gd::test_fall_out_costs_one_heart_and_returns_to_safe_ground`.
4. **App sent to background, or the Android Back button mid-level:** the game pauses and the
   pause overlay shows. Touch fingers that were down are released, so the hero doesn't keep
   running on resume. Test: Task 13 `test_level_flow.gd::test_focus_out_pauses_and_releases`
   and Task 14 `test_touch_router.gd::test_release_all`.
5. **Taking damage while guarding from behind or the side:** Totoy's lid only blocks the front
   120°. A hit from behind always does full damage, even mid-guard. Test: Task 10
   `test_combat_rules.gd::test_hit_from_behind_not_blocked`.

---

## File map

**Delete** (2D stage game):
- `scripts/stage/` (all of it)
- in `scripts/core/`: `stage_layout.gd`, `spawn_queue.gd`, `camera_math.gd`, `run_state.gd`,
  `stage_result.gd`
- in `scripts/ui/`: `hud.gd`, `touch_controls.gd`, `result_panel.gd`, `game_over_panel.gd`
- `scenes/stage.tscn`, `tools/cut_sprites.gd`, `data/stages/`, `data/rigs.json`
- the tests `tests/unit/test_{camera_math,queen_math,run_state,spawner,stage_layout,stage_result,hero_kit}.gd`
  and `tests/integration/test_stage_gap.gd`
- cut sprite PNGs under `assets/` if any exist

**Keep untouched for Plan 3:**
- `scripts/lobby/`, `scenes/lobby.tscn` (unreachable in Plan 1)
- `scripts/core/{save_game,roster,hero_state,stash,item,loot_roller,shop,tao,progress,quests,xp_curve,stat_block,hero_stats,combat_math,cooldown,db}.gd`
  and their tests
- `scripts/ui/{ui_kit,dialogue_box,pause_menu}.gd`

**Keep and adapt:** `scripts/core/touch_router.gd` (+ test), `scripts/game/{game,main}.gd`,
`project.godot`, `tools/smoke.sh`, `data/heroes.json`, `data/enemies.json`.

**Create:**
```
scripts/core/level_layout.gd      parsed data/levels/<id>.json + grid/marker queries
scripts/core/layout_validator.gd  structural checks + reachability (Plan 2 adds solvability)
scripts/core/hero_motion.gd       camera-relative move, speeds, ledge test, yaw turning
scripts/core/vitals.gd            hearts (quarters) + stamina
scripts/core/camera_rig.gd        recenter / lock framing / spring clamp math
scripts/core/targeting.gd         lock-on pick, cycle, break rules
scripts/core/combat_rules.gd      block arc, timed block, damage after block
scripts/core/combo_chain.gd       light-attack chain timing
scripts/core/enemy_brain.gd       melee enemy decision function
scripts/core/press_classifier.gd  tap vs hold (touch Attack button)
scripts/level/toon.gd             toon/outline material factory (cached)
scripts/level/kit.gd              placeholder piece factory (MultiMesh-friendly)
scripts/level/level_builder.gd    LevelLayout -> Node3D (pieces, collision, markers)
scripts/level/level.gd            level scene: build, spawn, checkpoints, death, exit, pause
scripts/level/hero.gd             CharacterBody3D controller + state machine
scripts/level/hero_input.gd       merges Input actions + TouchControls into one snapshot
scripts/level/figure.gd           placeholder capsule figure (head, body, colour, props)
scripts/level/follow_camera.gd    SpringArm3D camera using CameraRig
scripts/level/lock_on.gd          target holder, reticle, occlusion timer
scripts/level/hit.gd              HitInfo + Hitbox + Hurtbox (one file, three classes)
scripts/level/kits/hero_kit.gd    base kit
scripts/level/kits/totoy_kit.gd   arnis + lid
scripts/level/enemies/enemy.gd    base melee enemy using EnemyBrain
scripts/level/objects/{pushable_block,checkpoint,level_exit,ladder,crawl_zone}.gd
scripts/ui/hud3d.gd               hearts, stamina ring, reticle bar, interact prompt
scripts/ui/touch_controls3d.gd    stick, camera drag, buttons
assets/shaders/toon.gdshader
assets/shaders/outline.gdshader
scenes/level.tscn
data/levels/dev-room.json
tests/unit/test_{level_layout,layout_validator,hero_motion,vitals,camera_rig,targeting,combat_rules,combo_chain,enemy_brain,press_classifier,toon}.gd
tests/integration/test_{level_builder,level_flow}.gd
```

---

### Task 1: Clear the 2D stage game and set up the 3D project

**Files:**
- Delete: everything in the File map's Delete list.
- Modify: `project.godot`, `scripts/game/game.gd`, `scripts/game/main.gd`,
  `scripts/lobby/stage_panel.gd`, `tools/smoke.sh`, `data/heroes.json`, `data/enemies.json`.
- Create: `scenes/level.tscn` (a Node3D root with `scripts/level/level.gd`, which is a stub
  until Task 13).

**Interfaces:**
- Produces:
  - Autoload `Game`: `var selected_hero: String = "totoy"`, `var settings: Dictionary`
    (`{"cam_sens": 1.0, "cam_invert_y": false, "touch_auto_lock": true, "shake": true}`),
    `func start_level(id: String) -> void` (changes to `scenes/level.tscn` and sets
    `Game.level_id`), `var level_id: String = "dev-room"`.
  - `main.gd` boots straight into `start_level` with `--level=<id>` (default `dev-room`) and
    `--hero=<id>` (default `totoy`). The lobby is not reachable in Plan 1.
  - `Db.hero_def(id)` returns the new hero shape:
    `{name, color, damage_taken_mult, speed_walk, speed_run, kit}`.
  - `Db.enemy(id)` returns:
    `{name, color, hp, speed, aggro, attack_range, windup, recover, damage_q, poise}`.
  - `Db.level(id) -> Dictionary` reads `data/levels/<id>.json`, the same caching pattern as the
    old `Db.stage`, which is removed along with `stage_ids`.

- [ ] **Step 1: Delete** the files in the Delete list. Then
  `grep -rn "RunState\|StageResult\|StageLayout\|SpawnQueue\|CameraMath\|start_stage\|Db.stage\|Db.rigs" scripts tests`
  and remove or repoint every hit:
  - `stage_panel.gd` → `Game.start_level`.
  - `game.gd` loses `make_run` / `finish_stage` / `pay_continue`.
- [ ] **Step 2: Update `project.godot`:**
  - Replace the 2D layer names with the 3D physics layer names (Global Constraints).
  - Replace the input map with the Global Constraints actions, including the gamepad buttons and
    axes: left stick axes 0/1 for move, right stick axes 2/3 for cam, LT axis 4, RT axis 5.
  - Keep `pointing/emulate_touch_from_mouse=true`.
  - Remove the 2D `default_clear_color`; level environments set their own.
- [ ] **Step 3: Rewrite `data/heroes.json`** with the three heroes:

  | id | color | damage_taken_mult | speed_walk | speed_run | kit |
  |---|---|---|---|---|---|
  | `totoy` | `#c8372d` | 0.75 | 2.5 | 5.5 | `"totoy"` |
  | `nene` | `#e0a526` | 1.25 | 2.5 | 5.5 | `"totoy"` |
  | `teks` | `#6b3fa0` | 1.0 | 2.5 | 5.5 | `"totoy"` |

  `nene` and `teks` use the `"totoy"` kit until Plan 2.
- [ ] **Step 4: Rewrite `data/enemies.json`** with only `forest_imp`: `hp` 30, `speed` 3.5,
  `aggro` 10.0, `attack_range` 1.8, `windup` 0.6, `recover` 0.9, `damage_q` 2, `poise` 20,
  `color` `#4f7a3a`.
- [ ] **Step 5: Update `tools/smoke.sh`.** `SCENES` becomes
  `"res://scenes/level.tscn|--level=dev-room --hero=totoy"` and
  `"res://scenes/level.tscn|--level=dev-room --hero=nene"`. Drop the lobby entry until Plan 3.
- [ ] **Step 6: Commit** (per the owner's commit call):
  `refactor: remove 2D stage game, set up 3D project`.

### Task 2: LevelLayout: the level file format and parser

**Files:**
- Create: `scripts/core/level_layout.gd`, `data/levels/dev-room.json` (minimal version here;
  Task 13 fills it out).
- Test: `tests/unit/test_level_layout.gd`

**Format** (`data/levels/<id>.json`):
```json
{
  "id": "dev-room", "name": "Dev Room", "cell": 2.0, "kill_y": -10.0,
  "legend": {
    "#": {"piece": "wall"}, ".": {"piece": "floor"}, "^": {"piece": "floor", "h": 1},
    "/": {"piece": "ramp", "dir": "n"}, "H": {"piece": "ladder", "dir": "n", "h": 2},
    "_": {"piece": "crawl"}, " ": null
  },
  "grid": ["#####", "#.^.#", "#####"],
  "markers": [
    {"id": "start", "type": "start", "at": [1, 1], "facing": 0},
    {"id": "cp1", "type": "checkpoint", "at": [3, 1]},
    {"id": "imp1", "type": "enemy", "kind": "forest_imp", "at": [2, 1]},
    {"id": "blk1", "type": "block", "weight": "heavy", "at": [2, 1]},
    {"id": "exit", "type": "exit", "at": [3, 1]}
  ],
  "links": []
}
```
- **`grid` and `at`:** `grid` row 0 is north (−Z), and column 0 is west (−X). `at` is
  `[col, row]` (floats allowed).
- **Heights:** `h` is a floor height in levels (default 0). For a `ladder`, `h` is how many
  levels it climbs.
- **`dir`:** one of `n`, `e`, `s`, `w`. It's the direction you face while going **up** a ramp
  or ladder.
- **Pieces in Plan 1:** `floor`, `wall`, `ramp`, `ladder`, `crawl`, `void` (void is the same as a
  `null` legend entry).
- **Marker types in Plan 1:** `start`, `checkpoint`, `enemy`, `block`, `exit`, `camera_volume`.
  A `camera_volume` takes `size: [w, d]` in cells and `distance: float`.

**Interfaces:**
- Produces `class_name LevelLayout extends RefCounted`:
  - `static func parse(d: Dictionary) -> LevelLayout` (never null; problems go to `errors`)
  - `var id: String`, `var name: String`, `var cell: float`, `var kill_y: float`
  - `var width: int`, `var depth: int` (columns and rows; rows may be ragged: missing cells
    count as void)
  - `var errors: PackedStringArray`
  - `func cell_at(col: int, row: int) -> Dictionary`: `{piece, h, dir}`, or `{}` for void or
    out of bounds
  - `func is_walkable(col: int, row: int) -> bool`: true for floor, ramp, ladder, crawl
  - `func world_pos(col: float, row: float, h := -1) -> Vector3`:
    `x = (col + 0.5) * cell`, `z = (row + 0.5) * cell`, `y = h * 1.0`. When `h == -1`, `y` is the
    height of the floor cell at `floor(col), floor(row)`.
  - `func markers_of(type: String) -> Array` (Dictionaries, file order)
  - `func marker(id: String) -> Dictionary` (`{}` if absent)
  - `var links: Array` (pairs `[from_id, to_id]`)

- [ ] **Step 1: Write the failing tests:**
  - `test_parses_grid_and_heights`: on the 5×3 example, assert `width == 5`, `depth == 3`,
    `cell_at(2,1) == {"piece":"floor","h":1,"dir":""}`, and `cell_at(0,0).piece == "wall"`.
  - `test_out_of_bounds_is_void`: `cell_at(-1,0) == {}` and `cell_at(9,9) == {}`.
  - `test_world_pos_centres_cell_and_uses_floor_height`:
    `world_pos(2,1) == Vector3(5.0, 1.0, 3.0)` and `world_pos(1,1) == Vector3(3.0, 0.0, 3.0)`.
  - `test_unknown_legend_char_is_an_error`: the grid has `"X"` → `errors.size() == 1` and the
    error names `X` with its row and column.
  - `test_marker_outside_grid_is_an_error`: `at: [9, 9]` → an error naming the marker id.
  - `test_duplicate_marker_id_is_an_error`.
  - `test_markers_of_keeps_order`: two enemies → `markers_of("enemy")` returns them in file
    order.
- [ ] **Step 2: Implement `LevelLayout`** per the interface. Store the grid as an
  `Array[Array]` of resolved cell dicts at parse time.
- [ ] **Step 3: Write the minimal `dev-room.json`:** the 5×3 example above. Task 13 replaces it.
- [ ] **Step 4: Commit:** `feat(level): LevelLayout format and parser`.

### Task 3: LayoutValidator: structure and reachability

**Files:**
- Create: `scripts/core/layout_validator.gd`
- Test: `tests/unit/test_layout_validator.gd`

**Interfaces:**
- Consumes: `LevelLayout` (Task 2).
- Produces `class_name LayoutValidator extends RefCounted`:
  - `static func validate(l: LevelLayout) -> PackedStringArray`: returns `l.errors` plus these
    checks:
    - exactly one `start`
    - at least one `exit`
    - every `start`, `checkpoint`, `enemy`, `block` and `exit` marker sits on a walkable cell
    - every link endpoint is an existing marker id
    - the exit is reachable from the start
  - `static func reachable(l: LevelLayout, from: Vector2i) -> Dictionary`: `Vector2i -> true`
    for every reachable cell.
    - It's a 4-neighbour flood over walkable cells.
    - Moving from height `a` to height `b` is allowed when `b <= a` (dropping down), `b == a + 1`
      (ledge climb), or either cell is a ramp, or either cell is a ladder whose top reaches `b`.
    - `wall` and void cells are never entered. `crawl` cells are entered at their own height.

- [ ] **Step 1: Write the failing tests:**
  - `test_valid_room_has_no_errors`: on the Task 2 example, `validate(...) == []`.
  - `test_missing_start`, `test_two_starts`, `test_missing_exit`: each yields one error naming
    the problem.
  - `test_marker_on_wall_is_an_error`.
  - `test_link_to_unknown_id_is_an_error`.
  - `test_two_level_cliff_blocks_reachability`: the start is at h 0 and the exit at h 2 with no
    ramp or ladder → the error contains `"exit unreachable"`.
  - `test_ladder_makes_cliff_reachable`: same, plus a ladder `h: 2` between them → no errors.
  - `test_one_level_ledge_is_climbable`: h 0 → h 1 neighbour → reachable.
  - `test_dropping_down_is_allowed`: from h 2 down to h 0 is reachable, and back up is not.
- [ ] **Step 2: Implement** per the interface.
- [ ] **Step 3: Commit:** `feat(level): layout validator with reachability`.

### Task 4: Toon look: shaders and material factory

**Files:**
- Create: `assets/shaders/toon.gdshader`, `assets/shaders/outline.gdshader`,
  `scripts/level/toon.gd`
- Test: `tests/unit/test_toon.gd`

**Shaders:**
- **`toon.gdshader`** (spatial, Compatibility-safe):
  - uniforms `albedo: vec4 (source_color)`, `emission: vec4 (source_color)` default black,
    `bands: int = 3`, `rim_strength: float = 0.25`
  - in `light()`: diffuse is NdotL quantised into `bands` steps (floor of `NdotL * bands` over
    `bands`, with a 0.25 floor so shadows aren't black) × light colour × attenuation
  - a rim term on `1 - dot(NORMAL, VIEW)` above 0.6
- **`outline.gdshader`** (spatial):
  - `render_mode unshaded, cull_front`
  - in `vertex()`, `VERTEX += NORMAL * width`
  - uniforms `color: vec4` default `#14101a`, `width: float = 0.03`

**Interfaces:**
- Produces `class_name Toon extends RefCounted`:
  - `static func material(color: Color, outline := true, emission := Color.BLACK) -> ShaderMaterial`:
    cached per `(color, outline, emission)`. With `outline`, `next_pass` is the shared outline
    material.
  - `static func outline_material() -> ShaderMaterial`: a single shared instance.

- [ ] **Step 1: Write the failing tests:**
  - `test_same_args_return_same_instance`
  - `test_outline_sets_next_pass`: `material(c).next_pass == outline_material()`
  - `test_no_outline_has_no_next_pass`
  - `test_albedo_uniform_set`: `get_shader_parameter("albedo") == c`
- [ ] **Step 2: Write both shaders and `Toon`.**
- [ ] **Step 3: Commit:** `feat(look): toon and outline shaders`.

### Task 5: Placeholder kit + LevelBuilder

**Files:**
- Create: `scripts/level/kit.gd`, `scripts/level/level_builder.gd`,
  `scripts/level/objects/{ladder,crawl_zone,pushable_block,checkpoint,level_exit}.gd`
  (checkpoint and level exit are Area3D shells that emit signals; behaviour is in Task 13)
- Test: `tests/integration/test_level_builder.gd`

**Interfaces:**
- Consumes: `LevelLayout`, `Toon`.
- Produces:
  - **`class_name Kit extends RefCounted`:**
    - `static func mesh(piece: String, cell: float) -> Mesh`: shared per `(piece, cell)`.
      - `floor` is a box `cell × 0.4 × cell` with its top at local y 0.
      - `wall` is a box `cell × 3.0 × cell` with its base at y 0.
      - `ramp` is a wedge rising 1.0 over one cell toward `-Z`; it gets rotated by `dir`.
      - `ladder` is a thin box plus rungs on the north face.
      - `crawl` is a floor plus a ceiling slab at y 0.9.
    - `static func shape(piece: String, cell: float) -> Shape3D`: Box for floor and wall, a
      ConvexPolygon wedge for ramp.
    - `static func color(piece: String) -> Color`: floor `#3b4a3f`, wall `#2c3340`, ramp
      `#46584a`, ladder `#7a5a3a`, crawl `#3b4a3f`.
  - **`class_name LevelBuilder extends RefCounted`:**
    `static func build(l: LevelLayout) -> Node3D`. It returns a root named `l.id` with these
    children:
    - **`Geometry`:** one `MultiMeshInstance3D` per `(piece, h)`, using `Toon.material(Kit.color(piece))`.
      There's also one `StaticBody3D` per piece type, on layers `world` + `camera_block`, with a
      `CollisionShape3D` per cell.
      - Floors sit at `y = h`; a cell at h>0 also fills a pillar down to 0.
      - Walls stand on height 0 of their cell.
      - Ladders add a `Ladder` Area3D (group `ladder`, meta `top_y`).
      - Crawl adds a `CrawlZone` Area3D (group `crawl`).
    - **`Markers`:** one `Marker3D` per layout marker, named by its id, at `l.world_pos(at)`, with
      `set_meta("marker", dict)`.
    - **`Objects`:** these instantiate from markers. `block` → `PushableBlock` (meta `weight`),
      `checkpoint` → `Checkpoint`, `exit` → `LevelExit`, `camera_volume` → an Area3D in group
      `camera_volume` with meta `distance`.
    - Enemies are **not** spawned here. `Level` spawns them in Task 13, so the builder stays
      scene-free.
  - **`class_name PushableBlock extends AnimatableBody3D`:**
    - `var weight: String` (`"light"`/`"heavy"`)
    - `func try_push(dir: Vector3i, can_push_heavy: bool, layout: LevelLayout) -> bool`: moves
      exactly one cell along `dir`, with a 0.4 s tween, when the target cell is walkable at the
      same height and free (check with a shape query). It returns false otherwise.

- [ ] **Step 1: Write the failing integration test** `test_level_builder.gd`, which builds
  from a dict:
  - `test_builds_geometry_and_markers`: a 5×3 room → `Geometry` exists; total MultiMesh
    instance count for walls == number of `#` cells; `Markers/start` is at
    `l.world_pos(1,1)`.
  - `test_floor_collision_per_cell`: the floor StaticBody has as many shapes as there are floor
    cells.
  - `test_ladder_area_has_top`: a ladder at h 2 → its `Ladder` node has `top_y == 2.0`.
  - `test_block_marker_creates_pushable`: `Objects/blk1` is a `PushableBlock` with
    `weight == "heavy"`.
  - `test_heavy_block_refuses_without_strength`:
    `try_push(Vector3i(1,0,0), false, l) == false`, and the position is unchanged.
- [ ] **Step 2: Implement `Kit`, the object shells and `LevelBuilder`.**
- [ ] **Step 3: Commit:** `feat(level): placeholder kit and level builder`.

### Task 6: Hero controller (movement)

**Files:**
- Create: `scripts/core/hero_motion.gd`, `scripts/level/hero.gd`,
  `scripts/level/hero_input.gd`, `scripts/level/figure.gd`
- Test: `tests/unit/test_hero_motion.gd`

**Interfaces:**
- Produces:
  - **`class_name HeroMotion extends RefCounted`** (pure):
    - `static func camera_relative(input: Vector2, cam_yaw: float) -> Vector3`: `input.y < 0`
      is forward. The result is on the XZ plane with length `min(input.length(), 1)`.
    - `static func speed_for(input_len: float, walk: float, run: float) -> float`: 0 below
      0.15, `walk` up to 0.6, `run` above.
    - `static func ledge_climbable(foot_y: float, ledge_top_y: float) -> bool`: true when
      `0.4 < ledge_top_y - foot_y <= 1.3`.
    - `static func turn_toward(cur_yaw: float, target_yaw: float, max_step: float) -> float`:
      takes the shortest angle and never overshoots.
  - **`class_name HeroInput extends RefCounted`:** each physics frame `Level` calls
    `poll(touch: TouchControls3D)`. Fields: `move: Vector2`, `cam: Vector2`, and
    `pressed: Dictionary` / `held: Dictionary` / `released: Dictionary` keyed by action name.
    Keyboard and gamepad go through `Input`; touch values are merged in (touch wins on
    `move` when non-zero).
  - **`class_name Figure extends Node3D`:** `func setup(color: Color, height := 1.1)`. It
    builds a chibi placeholder from capsules and spheres: head radius 0.28, body capsule, a
    nose cube to show facing, all with `Toon.material`.
    `func set_crouch(on: bool)` squashes the figure to 60%. Plan 5 swaps it for real models.
  - **`class_name Hero extends CharacterBody3D`:**
    - `var hero_id: String`, `var vitals: Vitals` (Task 7), `var kit: HeroKit` (Task 11),
      `var input: HeroInput`, `var cam_yaw: float`
    - `var interact_target: Node3D` (the nearest interactable within 1.2 m in front, or null;
      Plan 1 sets it for `PushableBlock`s)
    - `signal died`, `signal hurt(quarters: int)`, `signal lid_returned`
    - `func setup(hero_id: String, layout: LevelLayout)`: reads `Db.hero_def`, sets
      `vitals.taken_mult = damage_taken_mult`, and builds the `Figure` and kit.
    - **States:** `IDLE, MOVE, AIR, LEDGE, LADDER, PUSH, DODGE, ACT, HURT, DEAD`. `ACT` is owned
      by the kit.
    - **Collider:** a capsule with radius 0.35 and height 1.1, which becomes 0.6 inside a
      `crawl` area.
    - **Gravity and jump:** gravity 24 m/s²; jump velocity 8.0; coyote time 0.12 s.
    - **Ledge climb:** while AIR, or MOVE pushing into a wall, cast a forward ray at chest height
      and a down ray from 1.4 m above the feet, 0.5 m forward. When `ledge_climbable` holds and
      the capsule fits on top, play a 0.45 s tween up and over.
    - **Ladder:** inside a `ladder` area, pushing toward its face → LADDER. `move.y` climbs at
      2.0 m/s. At `top_y` the hero steps off forward. Jump detaches.
    - **Push:** facing a `PushableBlock` within 0.9 m and holding `interact` plus a move
      direction → `try_push(grid dir, kit.can_push_heavy(), layout)`. The hero follows the
      block.
    - **Facing:** turns toward the move direction at 12 rad/s, or toward the lock target when
      locked (Task 9).
    - **Safe ground:** every 0.5 s while on a `floor` cell, store `last_safe: Vector3` (the
      centre of the current cell).

- [ ] **Step 1: Write the failing tests** `test_hero_motion.gd`:
  - `test_forward_input_with_zero_yaw_goes_minus_z`:
    `camera_relative(Vector2(0,-1), 0.0)` ≈ `Vector3(0,0,-1)`.
  - `test_yaw_rotates_input`: at yaw `PI/2`, forward ≈ `Vector3(-1,0,0)`.
  - `test_input_length_clamped`: `Vector2(1,-1)` → length 1.
  - `test_speed_bands`: 0.1 → 0, 0.5 → 2.5, 0.9 → 5.5.
  - `test_ledge_limits`: dh 0.3 → false, 1.0 → true, 1.3 → true, 1.4 → false.
  - `test_turn_toward_shortest_way`: cur 3.0, target −3.0, step 0.1 → result ≈ 3.1 (wraps
    through PI), and never overshoots when step > gap.
- [ ] **Step 2: Implement `HeroMotion`, `HeroInput`, `Figure`, `Hero`** (movement states only;
  ACT, HURT and DEAD hooks call into the kit and vitals from Tasks 7 and 11).
- [ ] **Step 3: Commit:** `feat(hero): 3D movement controller`.

### Task 7: Vitals: hearts and stamina

**Files:**
- Create: `scripts/core/vitals.gd`
- Test: `tests/unit/test_vitals.gd`

**Interfaces:**
- Produces **`class_name Vitals extends RefCounted`**:
  - `var max_quarters := 12`, `var quarters := 12`, `var taken_mult := 1.0`
  - `var stamina := 100.0`, `const STAMINA_MAX := 100.0`, `const REGEN := 40.0`,
    `const REGEN_DELAY := 0.8`
  - `func damage(q: int) -> int`: applies `ceili(q * taken_mult)`, minimum 1, and clamps at 0.
    It returns the quarters actually taken.
  - `func lose(q: int) -> void`: removes exactly `q` quarters, ignoring `taken_mult`, clamped at
    0 (used for falling out of the world).
  - `func heal(q: int) -> void`, `func refill() -> void`, `func is_dead() -> bool`
  - `func can_spend(cost: float) -> bool`
  - `func spend(cost: float) -> bool`: false (and no change) when it's not affordable.
    Otherwise it resets the regen timer.
  - `func tick(delta: float) -> void`: regen after the delay, capped at max.

- [ ] **Step 1: Write the failing tests:**
  - `test_totoy_mult_rounds_up`: mult 0.75, `damage(4)` → 3 taken, quarters 9.
  - `test_nene_mult`: mult 1.25, `damage(2)` → 3.
  - `test_minimum_one_quarter`: mult 0.75, `damage(1)` → 1.
  - `test_death_at_zero_and_clamped`: `damage(99)` → quarters 0 and `is_dead()`.
  - `test_spend_refuses_when_short`: stamina 20, `spend(25)` → false and stamina stays 20.
  - `test_regen_waits_for_delay`: `spend(50)`, then `tick(0.5)` → 50, then `tick(0.5)` → 58
    (0.2 s past the delay × 40).
  - `test_regen_caps_at_max`.
  - `test_lose_ignores_mult`: mult 0.75, `lose(4)` → quarters 8.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(core): hearts and stamina`.

### Task 8: Follow camera

**Files:**
- Create: `scripts/core/camera_rig.gd`, `scripts/level/follow_camera.gd`
- Test: `tests/unit/test_camera_rig.gd`

**Interfaces:**
- Produces:
  - **`class_name CameraRig extends RefCounted`** (pure):
    - `const DEFAULT_DISTANCE := 5.5`, `const PITCH_MIN := deg_to_rad(-55)`,
      `const PITCH_MAX := deg_to_rad(15)`, `const RECENTER_AFTER := 1.5`,
      `const RECENTER_SPEED := 2.0`
    - `static func recenter_yaw(cam_yaw: float, hero_yaw: float, idle: float, moving: bool, delta: float) -> float`:
      unchanged unless `moving` and `idle >= RECENTER_AFTER`. Then it turns toward
      `hero_yaw + PI` (the camera sits behind the hero) by at most `RECENTER_SPEED * delta`.
    - `static func lock_yaw(hero_pos: Vector3, target_pos: Vector3) -> float`: the yaw that puts
      the camera behind the hero looking at the target.
    - `static func clamp_pitch(p: float) -> float`
    - `static func spring_length(desired: float, hit_dist: float, margin := 0.2) -> float`:
      `min(desired, max(0.6, hit_dist - margin))` when `hit_dist >= 0`, otherwise `desired`.
    - `static func apply_input(yaw: float, pitch: float, cam: Vector2, sens: float, invert_y: bool, delta: float) -> Vector2`:
      returns the new (yaw, pitch). Base speed is 3 rad/s × `sens`, and `invert_y` flips pitch.
  - **`class_name FollowCamera extends Node3D`:**
    - Built as a `SpringArm3D` (collision mask `camera_block`, margin 0.2) containing a
      `Camera3D`. It follows `target: Hero` with position lag (lerp weight `1 - exp(-8·delta)`)
      at shoulder height 1.3.
    - `var yaw`, `var pitch`. Starts with pitch −20°.
    - Reads `Game.settings.cam_sens` and `cam_invert_y`.
    - When a `LockOn` has a target, yaw eases to `lock_yaw` and pitch to −15°.
    - Inside a `camera_volume`, the desired distance becomes that volume's `distance`.
    - `func recenter_now()`: snaps behind the hero over 0.25 s. The lock-on button uses it when
      nothing gets locked.
    - Exposes `yaw` to `Hero.cam_yaw`.

- [ ] **Step 1: Write the failing tests:**
  - `test_no_recenter_before_idle_threshold`
  - `test_recenter_moves_toward_behind_hero_capped`: from yaw 0 toward target PI with delta
    0.1 → result 0.2.
  - `test_lock_yaw_faces_target`: hero at origin, target at `(0,0,-5)` → yaw ≈ 0.
  - `test_pitch_clamped`
  - `test_spring_length_clamps_to_hit`: desired 5.5, hit 2.0 → 1.8; hit 0.5 → 0.6; no hit →
    5.5.
  - `test_invert_y_flips_pitch`
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(camera): follow camera with collision and recentering`.

### Task 9: Lock-on targeting

**Files:**
- Create: `scripts/core/targeting.gd`, `scripts/level/lock_on.gd`
- Test: `tests/unit/test_targeting.gd`

**Interfaces:**
- Produces:
  - **`class_name Targeting extends RefCounted`** (pure). A candidate is a Dictionary
    `{pos: Vector3, alive: bool, visible: bool, weak: bool}`.
    - `const MAX_DIST := 15.0`, `const BREAK_DIST := 20.0`, `const CONE_DEG := 70.0`
      (half-angle), `const OCCLUDED_BREAK := 1.5`
    - `static func pick(hero_pos: Vector3, fwd: Vector3, cands: Array) -> int`: the index, or
      −1.
      - It ignores dead, invisible, out-of-cone and beyond-`MAX_DIST` candidates.
      - Score is `angle_deg / CONE_DEG + dist / MAX_DIST`, lowest wins. `weak == true`
        subtracts 0.5.
    - `static func cycle(hero_pos: Vector3, cam_right: Vector3, cands: Array, current: int) -> int`:
      the next valid candidate clockwise by signed screen-angle around the hero. It wraps, and
      returns `current` when it's the only one.
    - `static func should_break(dist: float, alive: bool, occluded_for: float) -> bool`
  - **`class_name LockOn extends Node3D`:**
    - `var target: Node3D` (null when none), `signal changed(target)`
    - Candidates come from group `lockable`. They implement `lock_point() -> Vector3` and
      `is_alive() -> bool`.
    - `func toggle()`: when unlocked, picks; if none was found, calls
      `FollowCamera.recenter_now()`. When locked, releases.
    - `func next()`
    - **Occlusion:** a ray from the camera to `lock_point` on mask `world`, accumulating
      `occluded_for`.
    - **Reticle:** a `Sprite3D` billboard ring (procedural texture) at the target.
    - **Touch:** when `Game.settings.touch_auto_lock` is on and a touch session is active, it
      auto-picks when any `lockable` within 6 m emits `windup_started`.

- [ ] **Step 1: Write the failing tests:**
  - `test_picks_in_front_over_behind`
  - `test_nearest_of_two_in_cone`
  - `test_weak_point_preferred`
  - `test_no_candidates_returns_minus_one`
  - `test_dead_and_far_are_ignored`: one dead at 3 m and one alive at 16 m → −1.
  - `test_cycle_goes_clockwise_and_wraps`: three targets left, centre and right; from centre →
    right → left.
  - `test_cycle_single_target_stays`
  - `test_break_rules`: dist 21 → true; dead → true; occluded 1.6 → true; dist 10, alive,
    occluded 0.5 → false.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(combat): lock-on targeting`.

### Task 10: Hits and combat rules

**Files:**
- Create: `scripts/core/combat_rules.gd`, `scripts/level/hit.gd`
- Test: `tests/unit/test_combat_rules.gd`

**Interfaces:**
- Produces:
  - **`class_name CombatRules extends RefCounted`** (pure):
    - `const GUARD_ARC_DEG := 120.0`, `const TIMED_WINDOW := 0.2`,
      `const COUNTER_WINDOW := 0.8`, `const BLOCK_STAMINA := 10.0`
    - `static func in_guard_arc(guard_fwd: Vector3, from_dir: Vector3) -> bool`: `from_dir`
      points from the defender to the attacker. True when the XZ angle to `guard_fwd` is
      ≤ 60°.
    - `static func resolve_block(guarding: bool, guard_age: float, guard_fwd: Vector3, from_dir: Vector3, unblockable: bool) -> String`:
      returns `"none"`, `"block"` or `"timed"`. It's `"timed"` when blocked and
      `guard_age <= TIMED_WINDOW`.
    - `static func enemy_damage(base: int, is_counter: bool) -> int`: ×2 on a counter.
  - **In `hit.gd`:**
    - `class_name HitInfo extends RefCounted` with `damage_q: int` (vs hero),
      `damage: int` (vs enemy), `stagger: int`, `knock: Vector3`, `from_pos: Vector3`,
      `unblockable: bool`, `team: String`.
    - `class_name Hitbox extends Area3D`: `func fire(info: HitInfo, duration: float)` enables
      monitoring for `duration`. Each Hurtbox is hit at most once per fire.
    - `class_name Hurtbox extends Area3D`: has `owner_node`, which implements
      `take_hit(info: HitInfo) -> void`. Team filtering uses layers `hero_hit` / `enemy_hit`.

- [ ] **Step 1: Write the failing tests:**
  - `test_front_hit_blocked`
  - `test_hit_from_behind_not_blocked`: guard fwd −Z, attacker at +Z → `"none"`.
  - `test_side_edge_of_arc`: 59° → block, 61° → none.
  - `test_timed_block_window`: guard_age 0.15 → `"timed"`, 0.3 → `"block"`.
  - `test_unblockable_ignores_guard`
  - `test_counter_doubles_enemy_damage`
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(combat): hitboxes and block rules`.

### Task 11: Hero kit base + Totoy (arnis stick, trash-can lid)

**Files:**
- Create: `scripts/core/combo_chain.gd`, `scripts/level/kits/hero_kit.gd`,
  `scripts/level/kits/totoy_kit.gd`
- Modify: `data/heroes.json` to add `totoy.kit_stats`.
- Test: `tests/unit/test_combo_chain.gd`

**Totoy numbers** (`kit_stats`, all tunable):

| Move | Damage | Stagger | Timing |
|---|---|---|---|
| Light 1 / 2 | 10 | 8 | 0.32 s each |
| Light 3 (low sweep) | 15 | 20 | 0.45 s; knocks down poise ≤ 20 |
| Heavy (overhead) | 25 | 35 | 0.7 s; stamina 20 |
| Shield bash (light while guarding) | 5 | 30 | stamina 15 |
| Counter (light inside the counter window) | 20 (×2 rule → 40) | 50 | — |
| Lid throw | 12 | 10 | range 10 m; returns after 0.9 s or at range |

- No guarding while the lid is out.
- Dodge: a 0.35 s roll covering 3.5 m with 0.25 s of invulnerability; stamina 25. All heroes
  get it, and it lives in the base kit.

**Interfaces:**
- Consumes: `Hero`, `Vitals`, `Hitbox`/`HitInfo`, `CombatRules`, `LockOn`.
- Produces:
  - **`class_name ComboChain extends RefCounted`:** `const RESET := 0.6`, `const MAX := 3`,
    `func press(now: float) -> int`. It returns step 1..3; a press more than `RESET` after the
    last one restarts at 1, and step 3 is followed by step 1.
  - **`class_name HeroKit extends Node3D`** (base):
    - `var hero: Hero`, `func setup(hero: Hero, stats: Dictionary)`
    - Virtual methods: `light()`, `heavy()`, `guard(on: bool)`, `skill()`, `aim(on: bool)`
    - `func dodge() -> bool`: shared roll.
    - `func can_push_heavy() -> bool` (false), `func is_guarding() -> bool` (false)
    - `func on_hit(info: HitInfo) -> String`: returns `"none"`, `"block"` or `"timed"`; the base
      always returns `"none"`.
    - `func busy() -> bool`: true while an action animation runs. The hero is in the ACT state.
  - **`class_name TotoyKit extends HeroKit`:**
    - Overrides the above using the table. `can_push_heavy()` is true.
    - `on_hit` uses `CombatRules.resolve_block` with the lid forward.
      - On `"block"` it spends 10 stamina; if stamina is short, the guard breaks (0.6 s
        stagger).
      - On `"timed"` it opens the counter window.
    - Lid throw:
      - It's a `RigidBody3D`-free kinematic projectile node that flies toward the lock target, or
        forward if there's none.
      - It calls `take_hit` on Hurtboxes and `on_lid_hit()` on any node in group `switch`
        (Plan 2 adds switches).
      - It also emits `hero.lid_returned` when it's back.
    - The placeholder lid is a disc on the figure's left arm, the stick a thin box on the right.
      Each move plays a simple tween pose until Plan 5.

- [ ] **Step 1: Write the failing tests** `test_combo_chain.gd`:
  - `test_chain_counts_up`: presses at 0.0, 0.3, 0.6 → 1, 2, 3.
  - `test_chain_wraps_after_three`: a 4th press at 0.9 → 1.
  - `test_chain_resets_after_pause`: presses at 0.0 and 0.8 → 1, 1.
- [ ] **Step 2: Implement `ComboChain`, `HeroKit`, `TotoyKit`.** Add `kit_stats` to
  `data/heroes.json` for `totoy` with the table's numbers.
- [ ] **Step 3: Commit:** `feat(heroes): Totoy kit — arnis, lid block/counter, lid throw, dodge`.

### Task 12: Enemy base + forest imp

**Files:**
- Create: `scripts/core/enemy_brain.gd`, `scripts/level/enemies/enemy.gd`
- Test: `tests/unit/test_enemy_brain.gd`

**Interfaces:**
- Consumes: `Db.enemy(id)`, `Hitbox`/`Hurtbox`/`HitInfo`, `Figure`.
- Produces:
  - **`class_name EnemyBrain extends RefCounted`** (pure):
    `static func decide(state: String, dist: float, state_time: float, def: Dictionary, can_see: bool) -> String`.
    It returns the next state:
    - `idle` → `chase` when `can_see` and `dist <= aggro`.
    - `chase` → `windup` when `dist <= attack_range`, or → `idle` when `dist > aggro * 1.5`.
    - `windup` → `attack` after `windup` seconds.
    - `attack` → `recover` after 0.25 s.
    - `recover` → `chase` after `recover` seconds.
    - `stagger` → `chase` after 0.6 s.
    - `dead` stays `dead`.
  - **`class_name Enemy extends CharacterBody3D`** (group `lockable`):
    - `var kind: String`, `var hp: int`, `var poise: int`, `signal windup_started`,
      `signal died`
    - `func setup(kind: String)`, `func lock_point() -> Vector3` (head height),
      `func is_alive() -> bool`
    - `func take_hit(info: HitInfo) -> void`: subtracts hp and poise. When poise ≤ 0 it goes to
      `stagger` and poise resets. At hp ≤ 0 it goes to `dead`: a 0.6 s sink-and-fade, then it's
      freed.
    - **Telegraph:** on entering `windup`, the figure flashes white twice, leans back, a "!"
      `Label3D` appears, and it emits `windup_started`.
    - **Attack:** a 2.5 m lunge along its facing with a Hitbox (`damage_q` from def) active
      during `attack`.
    - **Movement:** chase steers straight at the hero (navmesh is Plan 2). Facing is locked
      during windup, which makes it dodgeable.
    - The figure is a smaller `Figure` (height 0.8) in the imp colour, with pointed ear cones.

- [ ] **Step 1: Write the failing tests:**
  - `test_idle_to_chase_when_seen_in_range`
  - `test_idle_stays_when_not_seen`
  - `test_chase_to_windup_in_attack_range`
  - `test_windup_waits_full_time`: state_time 0.5 → `windup`; 0.6 → `attack`.
  - `test_recover_is_punish_window`: recover 0.9 → still `recover` at 0.8.
  - `test_gives_up_when_far`: dist 16 with aggro 10 → `idle`.
  - `test_dead_stays_dead`
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(enemies): enemy base and forest imp`.

### Task 13: Level scene: build, spawn, checkpoints, death, exit, pause + the dev room

**Files:**
- Create: `scripts/level/level.gd` (replacing the Task 1 stub)
- Modify: `scenes/level.tscn`, `scripts/level/objects/{checkpoint,level_exit}.gd`,
  `data/levels/dev-room.json`
- Test: `tests/integration/test_level_flow.gd`

**Interfaces:**
- Consumes: everything above, plus `scripts/ui/pause_menu.gd` (adapt it to a 3D-agnostic
  overlay if needed).
- Produces **`class_name Level extends Node3D`:**
  - `func load_level(id: String, hero_id: String) -> void`:
    - `Db.level` → `LevelLayout.parse` → `LayoutValidator.validate`. Errors go to `push_error`,
      and the level still loads.
    - Then `LevelBuilder.build`.
    - It adds a `WorldEnvironment` (night: background colour `#0d0b16`, ambient `#2a2f4a` at
      0.5, depth fog `#151a2a` from 12 to 45 m).
    - It adds one `DirectionalLight3D` "moon" with colour `#b8c4ff`, energy 0.9, shadows on,
      angled about 50°.
    - It spawns the `Hero` at the `start` marker facing `facing`° yaw, with `FollowCamera`,
      `LockOn`, `HUD3D`, `TouchControls3D` and enemies from `enemy` markers.
  - `var respawn: Transform3D`: initially the start; touching a `Checkpoint` sets it. A
    checkpoint lights up (emission) and plays a chime.
  - **Death** (`hero.died`): fade out over 0.6 s, respawn at `respawn` with `vitals.refill()`,
    then fade in. Enemies keep their state.
  - **Fall out:** hero `y < layout.kill_y` → `vitals.lose(4)`. Then teleport to
    `hero.last_safe`. If
    that kills the hero, run the death flow.
  - **Exit** (`LevelExit` body_entered by the hero): a "Level clear" panel showing the level
    name and time, with Replay → `Game.start_level(id)`. Plan 3 routes this to the lobby.
  - **Pause:** `pause` action, `NOTIFICATION_APPLICATION_FOCUS_OUT` or
    `NOTIFICATION_WM_GO_BACK_REQUEST` → `get_tree().paused = true`, the pause overlay shows
    (Resume, Restart from checkpoint, Restart level), and `touch.release_all()` is called.
- **`dev-room.json`** must contain:
  - an open area with 3 `forest_imp`s
  - a 1-level ledge to climb
  - a 2-level cliff with a ladder
  - a ramp
  - a narrow 1-cell corridor 6 cells long, with a `camera_volume` at distance 3.0
  - a crawl gap
  - a heavy block that has to be pushed one cell to open the path to the exit
  - a pit (void cells) beside a walkway, to test falling out
  - a checkpoint before the imps, and the exit

  It must pass `LayoutValidator.validate` with no errors (the block doesn't count for
  reachability in Plan 1).

- [ ] **Step 1: Write the failing integration tests** `test_level_flow.gd`, which instance
  `scenes/level.tscn` and call `load_level("dev-room", "totoy")`:
  - `test_dev_room_validates`: `LayoutValidator.validate(LevelLayout.parse(Db.level("dev-room"))) == []`.
  - `test_hero_spawns_at_start`: the hero's global position ≈ `layout.world_pos(start.at)`
    (+ capsule half height, ±0.6).
  - `test_enemies_spawned_from_markers`: 3 nodes in group `lockable`.
  - `test_fall_out_costs_one_heart_and_returns_to_safe_ground`: set `hero.last_safe`, place the
    hero at `y = kill_y - 1`, step 2 physics frames → `vitals.quarters == 8` and the hero is
    within 0.6 m of `last_safe`.
  - `test_checkpoint_sets_respawn`: emit the checkpoint's signal with the hero →
    `level.respawn.origin` ≈ the checkpoint position.
  - `test_death_respawns_with_full_hearts`: `vitals.damage(99)`, then wait out the fade (step
    ~80 frames) → quarters 12 and the hero at `respawn`.
  - `test_focus_out_pauses_and_releases`: send `NOTIFICATION_APPLICATION_FOCUS_OUT` →
    `get_tree().paused` and `touch.active_fingers() == 0`.
- [ ] **Step 2: Implement `Level`, finish `Checkpoint`/`LevelExit`, and write the full
  `dev-room.json`.**
- [ ] **Step 3: Commit:** `feat(level): level flow and dev room`.

### Task 14: Touch controls (3D) + HUD

**Files:**
- Modify: `scripts/core/touch_router.gd` (+ `tests/unit/test_touch_router.gd`)
- Create: `scripts/core/press_classifier.gd`, `scripts/ui/touch_controls3d.gd`,
  `scripts/ui/hud3d.gd`
- Test: `tests/unit/test_press_classifier.gd`, `tests/unit/test_touch_router.gd` (extend)

**Interfaces:**
- Consumes: `TouchRouter` (existing: `press`/`move`/`release`, finger → action), `HeroInput`,
  `Vitals`, `LockOn`.
- Produces:
  - **`TouchRouter` additions:** `func release_all() -> Array` returns the actions released,
    and `func active_fingers() -> int`. Keep the existing API and tests.
  - **`class_name PressClassifier extends RefCounted`:** `const HOLD := 0.35`,
    `static func classify(duration: float) -> String` returns `"light"` below `HOLD`, otherwise
    `"heavy"`. The `TouchControls3D` Attack button fires heavy as soon as a hold crosses `HOLD`,
    not on release.
  - **`class_name TouchControls3D extends CanvasLayer`:** visible only after the first touch
    event (it hides again on keyboard or gamepad input).
    - **Stick:** a dynamic stick in the left 40% of the screen. The origin is where the finger
      lands, the radius 90 px, and it writes `move: Vector2`.
    - **Camera drag:** any finger landing in the right 60% that doesn't hit a button drags the
      camera, writing `cam` at 0.006 rad per px × `cam_sens`.
    - **Buttons** (right side, thumb arc; Rect2s computed from the viewport size): **Attack**
      (big), **Dodge**, **Guard/Aim** (held; the label is per hero: Totoy "Guard"), **Skill**,
      **Lock** (tap lock/next, swipe down 60 px to release), **Jump**, and **Interact** (only
      shown while `hero.interact_target` is set).
    - `func active_fingers() -> int`, `func release_all()`
  - **`class_name HUD3D extends CanvasLayer`:**
    - **Hearts** top-left, drawn as quarter-filled heart shapes.
    - A **stamina ring** next to the hero's screen position (it shows only when below max).
    - The **locked enemy's hp bar** under the reticle.
    - An **interact prompt**: a bottom-centre label with key or button text per device.
    - A one-line **objective** label, top-centre, set by `Level` (`"Reach the exit"`).

- [ ] **Step 1: Write the failing tests:**
  - `test_press_classifier.gd`: 0.2 → light; 0.35 → heavy; 1.0 → heavy.
  - Extend `test_touch_router.gd`:
    - `test_release_all`: press two fingers on two buttons → `release_all()` returns both
      actions and `active_fingers() == 0`.
    - `test_active_fingers_counts`.
- [ ] **Step 2: Implement.**
- [ ] **Step 3: Commit:** `feat(ui): 3D touch controls and HUD`.

### Task 15: Verification pass (run only when the owner asks)

Nothing above has been run. This task is the first time Godot executes the new code.

- [ ] **Step 1: Check the engine.** Run
  `/Applications/Godot.app/Contents/MacOS/Godot --version` and expect `4.7.2.stable…`. If it
  differs, stop and tell the owner.
- [ ] **Step 2: Import.**
  `"$GODOT" --headless --path . --import` → no `Parse Error` or `SCRIPT ERROR` lines in the
  output.
- [ ] **Step 3: Unit and integration tests.**
  `"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit,res://tests/integration -gexit`
  → all pass. Fix failures with superpowers:systematic-debugging and re-run.
- [ ] **Step 4: Smoke.** `./tools/smoke.sh` → `ok` for both dev-room entries.
- [ ] **Step 5: Desktop play-through** of `dev-room` (windowed run, or preview tools if a
  web export is set up). Bible milestones 1–2 acceptance:
  - movement, camera, interaction and collision work through the whole room
  - the corridor camera never clips
  - ledge, ladder, ramp, crawl, block push and the pit fall all behave
  - lock-on picks the intended imp, cycles, breaks predictably, and recenters when there's
    nothing to lock
  - the arnis combo, heavy, bash, block, timed counter and lid throw all read clearly
  - the imp's windup is readable and dodgeable
  - the checkpoint, death respawn and exit panel work
  - touch layout works with mouse-emulated touch

  Screenshot proof.
- [ ] **Step 6: Report** to the owner what passed and what didn't, plus tuning notes, and save
  them to `docs/plan1-followups.md`. Don't start Plan 2 until the owner says so.
