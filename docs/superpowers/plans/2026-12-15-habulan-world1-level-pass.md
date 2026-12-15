# Habulan — World 1 level pass + v0.2.0 ship Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** World 1 gets hilly forest terrain, longer levels that climb up and down and cross ravines, clear puzzle hints and a playtime check. Then v0.2.0 is prepared to ship.

**Architecture:** An optional per-level greyscale heightmap gives the forest (wall cells) visual hills, built as one mesh. Trees and rocks stand on it. The grid stays the only truth for collision, the solver and the navmesh. New `hint` decor markers and a validator rule make every main-path puzzle signposted. A pure `Playtime` estimator checks the target lengths in tests. The six World 1 JSON layouts are then reworked.

**Tech Stack:** Godot 4.7.2 (GDScript, gl_compatibility), GUT, the existing layout JSON + `LevelBuilder`.

**Spec:** `docs/superpowers/specs/2026-12-15-habulan-world1-level-pass-design.md` (and the base spec `2026-11-26-habulan-3d-adventure-design.md`).

## Global Constraints

- The constraints from Plans 1–5 still apply. Cells are 2.0 m, one height level is 1.0 m, and the heroes are `totoy`, `nene` and `teks`.
- **Owner's working rule:** implementers don't run Godot. The controller runs `--import` → GUT → smoke → screenshots once, in Task 8.
- **Commits:** one local commit per task, with the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never push, tag or deploy without the owner's word.
- **Heightmap:**
  - The file is `data/levels/<id>_height.png`, one pixel per cell. Black is 0 m and white is **8 m** (`HeightField.MAX_M = 8.0`).
  - It is optional: the layout field `"heightmap": "<id>_height.png"` turns it on, and a missing field means today's look.
  - It changes visuals only. Collision, the solver and the navmesh never read it.
- **Terrain edge rule:** a corner touching any walkable cell sits at that cell's floor height (the highest one if there are several). Otherwise forest meets path with gaps.
- **Length targets** (first-time play estimate, minutes):
  - 1-1, 1-2, 1-3, 1-4 and 1-D: **8–12**.
  - 1-B: **3–5**.
  - Each target holds for every hero.
- **Per level, after the rework** (1-1…1-4 and 1-D):
  - ≥1 `encounter` with gates.
  - ≥1 mixed group: an encounter whose enemies include melee and ranged/flier kinds.
  - ≥1 elite with ≥2 helpers.
  - Every `switch` and every main-path `barrier`/cracked-wall object has a `hint` marker within **3 cells**, unless it is tagged `"secret": true`.
- **Outdoor levels** (theme `forest`: 1-1…1-4) each have:
  - a heightmap,
  - walkable heights spanning at least 0…2,
  - at least one ravine of `void` cells crossed by a `bridge`.
- **Performance:** the terrain is one `MeshInstance3D` per level. Tree counts per level must not rise by more than 25% over today's.
- **v0.2.0:**
  - Android `version/code=6` and `version/name="0.2.0"`; `project.godot` `config/version="0.2.0"`.
  - The APK should be ≤ 25 MiB if reachable. Otherwise report its size.

## Review Focus

- **A heightmap of the wrong size** (fewer or more pixels than the grid): sample with clamping and no crash. The test is in Task 1.
- **A missing heightmap file:** push a warning, build with a flat surround, and add a layout error only if the file is named but missing. The test is in Task 1.
- **A raised path cell next to tall forest:** the corner snaps to the path height and the forest never cuts into the path. The test is in Task 1.
- **A secret puzzle with no hint:** allowed. A non-secret one with no hint fails validation. The test is in Task 3.
- **A hero who can't use a new bridge or ravine route:** the per-hero solver already covers this, so every reworked layout must pass the existing `test_*_validates` tests for all heroes (Tasks 5–7).

---

### Task 1: HeightField and layout field

**Files:**
- Create: `scripts/core/height_field.gd`
- Modify: `scripts/core/level_layout.gd` (parse `heightmap`)
- Test: `tests/unit/test_height_field.gd`

**Interfaces:**
- Produces:
  - `class_name HeightField extends RefCounted`.
  - `const MAX_M := 8.0`.
  - `static func from_image(img: Image) -> HeightField`.
  - `static func load_for(l: LevelLayout) -> HeightField` returns null when the layout has no heightmap.
  - `func raw_at(col: int, row: int) -> float` returns metres, clamped to the image.
  - `func corner_height(l: LevelLayout, ix: int, iz: int) -> float` averages the 4 cells around the corner, then applies the edge rule.
- `LevelLayout`:
  - `var heightmap: String = ""` is read from `d.heightmap`.
  - A named file that doesn't exist under `res://data/levels/` adds the error `"heightmap '<f>' not found"`.

- [ ] **Step 1: Write failing tests** (`test_height_field.gd`)
  - `test_raw_scales_grey_to_metres`: a 2×1 image with pixels 0.0 and 1.0 gives `raw_at` 0.0 and 8.0.
  - `test_raw_clamps_outside`: on that image, `raw_at(5, 9)` equals `raw_at(1, 0)`.
  - `test_corner_snaps_to_walkable_floor`:
    - A layout with grid `["##", "#^"]` (`^` = floor h 1) and an all-white image.
    - `corner_height(l, 1, 1)` is 1.0, because it touches the walkable cell.
    - `corner_height(l, 0, 0)` is 8.0.
  - `test_missing_file_is_layout_error`: parsing with `"heightmap": "nope.png"` gives `l.errors` containing `"heightmap 'nope.png' not found"`.
  - `test_no_field_means_null`: `HeightField.load_for(l)` is null for a layout without the field.
- [ ] **Step 2: Note the expected result.** The controller runs GUT later; these tests fail until Step 3.
- [ ] **Step 3: Implement** `HeightField` and the `LevelLayout` parse field to the interfaces above. The image is loaded with `Image.load_from_file(ProjectSettings.globalize_path(...))`, with `Image.new().load` as the fallback; the image is not imported as a texture. Add `.png` heightmaps to the export include filter in `export_presets.cfg` (`include_filter` gets `data/levels/*.png`).
- [ ] **Step 4: Commit** with `feat: HeightField reads per-level heightmaps`.

### Task 2: Terrain mesh and objects on the hills

**Files:**
- Modify: `scripts/level/level_builder.gd`
- Test: `tests/integration/test_level_builder.gd` (add tests)

**Interfaces:**
- Consumes: `HeightField.load_for`, `corner_height`, `raw_at` (Task 1).
- Produces:
  - `static func terrain_mesh(l: LevelLayout, hf: HeightField) -> ArrayMesh`. Each wall cell that is not a hut gets one quad with its 4 corners from `corner_height`. Normals are generated. The colour is `Kit.color("floor")`, darkened by 15%.
  - The child node is named `"Terrain"` under the geometry node and is added only when `hf != null` and the theme is `forest`.
  - `tree_transforms`/`pine_transforms` gain an optional `hf: HeightField = null`. With it, each tree's y rises by `hf.raw_at(col, row)`, or by the corner average if `raw_at` would float the tree above the quad. Use the quad's centre: the average of its 4 corners.
  - `rock_face` cells and `rock`/`log` decor markers on wall cells are raised the same way.

- [ ] **Step 1: Write failing tests**
  - `test_terrain_node_only_with_heightmap`: build `test-forest` (no heightmap) and there is no `Terrain`. Build it with the layout dict copied plus a heightmap (write a tiny PNG to `user://` and point at it through a test-only absolute path, which `load_for` accepts when the path starts with `user://`), and `Terrain` exists with `mesh.get_surface_count() == 1`.
  - `test_tree_stands_on_hill`: with an all-white map, every tree trunk origin y in a wall cell that touches no walkable cell is ≥ 8.0 − 0.01. Use `tree_transforms(l, col, row, hf)`.
  - `test_terrain_vertex_count`: vertex count = 6 × (the number of non-hut wall cells).
- [ ] **Step 2: Implement** to the interfaces above. Add the terrain inside `_build_geometry` after the floor tools. Pass `hf` through `_add_themed_wall`. Keep the flat cones and pines path unchanged when `hf == null`.
- [ ] **Step 3: Commit** with `feat: forest hills from heightmaps; trees stand on them`.

### Task 3: Hint markers and the signposting rule

**Files:**
- Modify: `scripts/level/level_builder.gd` (`_make_decor`: `hint`)
- Modify: `scripts/core/layout_validator.gd` (`_check_hints`)
- Test: `tests/unit/test_layout_validator.gd`, `tests/integration/test_level_builder.gd`

**Interfaces:**
- Marker: `{"type": "hint", "kind": "glow"|"scratch"|"prints", "at": [c, r], "dir"?: "n|e|s|w"}`.
- The builder draws decor only, with no collision:
  - `glow`: a small emissive warm-orange (`#ffb347`) orb at 1.2 m that bobs ±0.1 m (a `Tween` loop).
  - `scratch`: 3 thin dark slabs on the nearest wall face.
  - `prints`: 4 flat dark ovals stepping along `dir`.
- The validator error is `"puzzle '<id>' has no hint within 3 cells"`. It applies to `switch`, `barrier` and `lever` markers without `"secret": true`. Distance is Chebyshev, in cells.

- [ ] **Step 1: Write failing tests**
  - `test_unhinted_switch_fails`: a layout with a switch and no hint has the error.
  - `test_hint_within_3_ok`: a hint 3 cells away gives no error.
  - `test_secret_switch_needs_no_hint`: a switch with `"secret": true` and no hint gives no error.
  - `test_hint_decor_built` (integration): a layout with one hint of each kind builds 3 nodes in the `hints` group.
- [ ] **Step 2: Implement** `_check_hints` (called from `validate`) and the `hint` decor. Register `hint` in `LevelLayout` marker parsing if it keeps a known-types list.
- [ ] **Step 3: Commit** with `feat: hint markers; every puzzle signposted within 3 cells`.

### Task 4: Playtime estimator

**Files:**
- Create: `scripts/core/playtime.gd`
- Create: `tools/dev/playtime_table.gd` (prints the table: `--script`, run by the controller)
- Test: `tests/unit/test_playtime.gd`

**Interfaces:**
- `class_name Playtime`.
- `static func estimate_minutes(l: LevelLayout, hero_id: String) -> float`.
- Constants:
  - `WALK_FACTOR := 2.2`: an explorer moves at run speed ÷ 2.2 on average.
  - Allowances: `PER_ENEMY_S := 12.0`, `PER_ELITE_S := 35.0`, `PER_ENCOUNTER_S := 30.0`, `PER_PUZZLE_S := 45.0` (each switch, plate, block, lever and brazier), `PER_NPC_S := 20.0`, `PER_BOSS_S := 150.0`.
  - Hero kill-speed multiplier: totoy 1.0, nene 1.15, teks 1.1.
- Path length is the number of `path` cells × `l.cell`. The run speed comes from `res://data/heroes/<id>.json` `speed_run`, with a fallback of 5.5.
- `const TARGETS := {"1-1": [8, 12], "1-2": [8, 12], "1-3": [8, 12], "1-4": [8, 12], "1-D": [8, 12], "1-B": [3, 5]}`.

- [ ] **Step 1: Write failing tests**
  - `test_empty_layout_is_zero`.
  - `test_counts_enemies_and_puzzles`: a hand layout with 2 enemies, 1 switch and a 10-cell path gives `(10*2/ (5.5/2.2) + 2*12 + 45) / 60` for totoy, within 0.01.
  - `test_world1_within_targets`: for every level in `TARGETS` and every hero, the estimate is inside its range. This is expected to fail until Tasks 5–7.
- [ ] **Step 2: Implement** the estimator, and the tool, which prints `id hero minutes target ok`.
- [ ] **Step 3: Commit** with `feat: playtime estimator with World 1 targets`.

### Task 5: Rework 1-1 and 1-2 (outdoor)

**Files:**
- Modify: `data/levels/1-1.json`, `data/levels/1-2.json`
- Create: `data/levels/1-1_height.png`, `data/levels/1-2_height.png`
- Create: `tools/dev/make_heightmap.gd`. It writes `<id>_height.png` from a layout: each wall cell's height is `min(8, 1.2 × distance to the nearest walkable cell in cells)` plus seeded value noise ±1.5 m (seed = layout `seed`), and walkable cells are 0. The controller runs it. Implementers may also write the PNG directly from Python with the stdlib `zlib` + `struct` PNG writer kept in `tools/dev/png_gray.py`.
- Modify: `tests/integration/test_world1.gd` (the existing validates/builds tests stay green)

- [ ] **Step 1: Extend the World 1 tests**, which first fail on today's layouts:
  - `test_outdoor_levels_have_relief`: for 1-1…1-4, `heightmap != ""`, the walkable heights include 0 and ≥2, and there is ≥1 `void` cell adjacent to a `bridge` cell.
  - `test_variety_per_level`: for 1-1…1-4 and 1-D:
    - ≥1 encounter linked to a gate.
    - ≥1 encounter whose enemy kinds include a melee kind and a ranged or flier kind (the kinds come from the existing enemy roster definitions).
    - ≥1 enemy marker with `"elite": true` that has ≥2 other enemies within 4 cells.
- [ ] **Step 2: Rework 1-1 (Old Footpath).**
  - Grow the grid to about 80×44.
  - Add a climb to an h2 lookout over the valley (ramps and a ladder for every hero).
  - Add a ravine with a plank bridge.
  - Add a gate-locked ambush of imps plus wisps in the clearing after the ledge.
  - Add an elite imp with 2 helpers before the exit.
  - Put hints on every switch.
  - Keep the Ermitanyo intro, the hidden route and each hero's extras.
  - Update `path` and `notes`.
- [ ] **Step 3: Rework 1-2** the same way.
  - Grow to about 84×46.
  - Its existing h3 climb becomes the main route up.
  - A second ravine leads to a shortcut back down.
  - Add a mixed bats-and-husks encounter.
- [ ] **Step 4: Generate the heightmaps** with `make_heightmap.gd`, and set `"heightmap"` in both layouts.
- [ ] **Step 5: Commit** with `feat(levels): 1-1 and 1-2 climb, cross ravines, longer with ambushes`.

### Task 6: Rework 1-3 and 1-4 (outdoor)

Same as Task 5, for `1-3.json` and `1-4.json` and their heightmaps.
- **1-3:** the forest edge village approach. Add a ridge walk at h2 with ranged husks below, a ravine bridge to the hamlet's back, and the spirit nest guarded by an elite.
- **1-4:** the hut valley. Add a descent from h2 into a hollow, a gate-locked encounter at the huts, and a heavy-lever puzzle with `scratch` hints.
- [ ] **Step 1: Rework both layouts.**
- [ ] **Step 2: Generate the heightmaps.**
- [ ] **Step 3: Commit** with `feat(levels): 1-3 and 1-4 relief, ridges and longer routes`.

### Task 7: Rework 1-D and tune 1-B; hit the length targets

- **1-D (shrine, indoor, no heightmap):**
  - Add a second floor wing (h1–h2 via ramps).
  - Add one more locked-gate encounter and an elite room.
  - Put hints on the brazier and torch puzzles.
- **1-B (arena):** no new areas. Add pillars (h1 floor cells) for cover against the Aswang's dives, and only if the estimate is under 3 min, one pre-fight encounter in the approach.
- Then adjust the enemy counts and extra rooms in any level that `tools/dev/playtime_table.gd` reports outside its target, until `test_world1_within_targets` passes on paper (the implementer computes the estimate by hand from the formula).
- [ ] **Step 1: Rework 1-D and tune 1-B.**
- [ ] **Step 2: Balance all six levels** against the targets.
- [ ] **Step 3: Commit** with `feat(levels): 1-D wing, 1-B cover pillars; World 1 within length targets`.

### Task 8: Controller verification run

- [ ] **Step 1:** `tools/dev/make_heightmap.gd` for 1-1…1-4 (if the PNGs weren't written directly), then `godot --headless --import`.
- [ ] **Step 2:** GUT, all tests. Expected: every test passes (455 + the new ones), with only the 4 old parked pending tests.
- [ ] **Step 3:** `tools/smoke.sh`. Expected: all levels ok.
- [ ] **Step 4:**
  - Run `tools/dev/playtime_table.gd`. Every row should be ok.
  - Take a screenshot of each outdoor level (`shot_level.gd`), saved to `docs/screens/<id>-relief.png`.
  - Check tree counts against Plan 5 (`LevelBuilder.last_groups`) and stay within +25%.
- [ ] **Step 5:** Fix what the run finds, with one commit per fix.

### Task 9: v0.2.0 release prep (local), then ship on the owner's word

- [ ] **Step 1:** Bump `export_presets.cfg` (`version/code=6`, `version/name="0.2.0"`) and `project.godot` `config/version="0.2.0"`. Commit with `chore: 0.2.0`.
- [ ] **Step 2: Build the APK** and measure it.
  - If it's over 25 MiB:
    - Set ETC2/ASTC VRAM compression for model textures.
    - Exclude `docs/`, `tests/`, `tools/` and unused audio in the export filters.
    - Rebuild.
  - Report the final size. Commit the export-setting changes.
- [ ] **Step 3:** Create the local branch `old-2d` at the current `main` (`988d796`) and never push it. `main` is to be reset to `habulan-3d`. Do this only after the owner says go, because it needs a force-push of `main`.
- [ ] **Step 4 (owner's go):**
  - Push `main`.
  - Tag `v0.2.0` (the CI release builds the APK).
  - Deploy the web build to habulan.pages.dev, gzipping `index.wasm` as `release.sh` does.
  - Update the portfolio Habulan page with the new screens and text, then deploy it.
