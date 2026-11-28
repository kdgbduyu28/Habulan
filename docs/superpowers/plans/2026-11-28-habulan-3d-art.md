# Habulan 3D — Art pass (no Blender) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the capsule placeholders with real-looking art. The game should look like a
moonlit toon adventure:
- Rigged KayKit characters for the heroes and the people in the game, recoloured to the
  owner's sheets.
- Code-built folklore enemies and props.
- KayKit Halloween and dungeon pieces dressing World 1.

**Architecture:**
- `Figure` keeps its class name and API, so heroes, NPCs, enemies and the lobby don't
  restructure. It gains a model-backed mode (`setup_model`) that loads a KayKit glTF, applies
  a look from `data/looks.json`, plays named animation states and exposes the hand and head
  slots for props.
- The level builder swaps its placeholder meshes for glTF meshes extracted into `Kit`, as
  MultiMesh where it batches today. Collision is untouched.
- Enemies get code-built bodies in one file per family.

**Tech Stack:**
- Godot 4.7.2 GDScript, Compatibility renderer, GUT 9.7.1.
- glTF imports. The CC0 files are already in `assets/models/kaykit/`, fetched by
  `tools/fetch_models.sh`.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md`
- "Look and art pipeline", amended 2026-11-28: no Blender.
- Combat: every attack has a wind-up, a sound and a movement cue, and every audio cue has a
  visual equivalent.
- Size: "web download under ~60 MB", and Cloudflare caps each file at 25 MiB.

## Global Constraints

- **Rules from Plans 1–4 and polish still apply:**
  - Implementers don't run Godot; the controller runs `--import`, GUT, smoke and screenshots.
  - One local commit per task, with the trailer
    `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
  - Never push or tag.
- **Assets:** use only files under `assets/models/kaykit/` plus code-built meshes. No other
  downloads.
  - Every material on a model is replaced with the toon shader (`Toon`): stepped light plus
    outline.
  - Add credits for all three packs to `CREDITS.md`. They are CC0, by Kay Lousberg,
    www.kaylousberg.com.
- **Sizes:** the game's height units stay as they are. The hero stands
  `Hero.STAND_HEIGHT` (1.1 m), and NPCs keep their marker heights.
  - KayKit bodies span y 0 → 2.19 in model units (head top, without hats).
  - `Figure.setup_model` scales the model so the visible body (feet to head top) equals the
    `height` argument.
- **Collision and gameplay are unchanged.**
  - No hitbox, hurtbox, collision shape, timing or tuning value changes.
  - Animation is visual only. Gameplay timers stay the source of truth, and clips are sped
    up or slowed to fit them.
- **Every enemy keeps its readable tell:** the wind-up pose or colour exists for every attack,
  and the white hit-flash and wind-up flash still work on the new meshes. `Feedback.flash_white`
  overlays every `MeshInstance3D`, which includes skinned meshes.
- **Performance target:** at most 12 skinned characters on screen.
  - Non-skinned props are batched with `MultiMeshInstance3D` wherever there are more than 4 of
    the same mesh in a level.
  - No real-time lights beyond the existing moon light and the lantern omni lights.
- **Size budget:** the exported `.pck` must stay under **25 MiB** (Cloudflare's per-file cap).
  - Unused KayKit files must not be exported. Use `exclude_filter` in `export_presets.cfg`
    for both presets.
  - The web build total stays under 60 MB.
- **Headless:** GUT runs with the dummy renderer. It drops MultiMesh instance transforms, so
  test the transforms the builder computes, not the ones a MultiMesh returns. Polish Task 6
  found this.

## Review Focus

1. **Hero swap mid-level, and restart:** `Hero.set_hero` replaces the Figure. The old model,
   its AnimationPlayer and its attached props must be freed, with no orphan nodes and no
   doubled props. Test: Task 2, `test_set_hero_twice_no_leftover_props`.
2. **Crouch and crawl:** `set_crouch` used to squash the capsule. With a model it must still
   lower the visible height under the crawl ceiling (`Kit.CRAWL_CEILING`), so the model
   doesn't poke through. Test: Task 1, `test_crouch_lowers_model_under_crawl_ceiling`.
3. **Lobby and pause run while the tree is paused:** the lobby and dialogue pause the tree.
   Idle animations in the lobby must keep playing (process mode), and in-level models must
   freeze while paused. Test: Task 3, `test_lobby_seat_idle_plays_while_paused`.
4. **Hit-flash and tells on skinned meshes:** the white flash (`material_overlay`) and the
   enemy wind-up colour must not be lost when a look swaps materials. Test: Task 1,
   `test_flash_white_reaches_model_meshes`.
5. **Missing clip names:** a look or state that names a clip the glb doesn't have must fall
   back to `Idle` without errors. GUT fails on `push_error`. Test: Task 1,
   `test_unknown_state_falls_back_to_idle`.

---

## File map

| File | Responsibility |
|---|---|
| `scripts/level/figure.gd` (modify) | Placeholder or model-backed character visual. API: `setup`, `setup_model`, `play`, `slot`, `body`, `set_crouch` |
| `data/looks.json` (create) | Per-character look: base model, hidden parts, part tints, idle clip |
| `scripts/level/hero_props.gd` (create) | Code-built signature props (lid, stick, slingshot, pouch, cap, cards, cape tint) attached to slots; shared by kits and lobby |
| `scripts/level/hero_anim.gd` (create) | Maps hero state and kit actions to Figure states |
| `scripts/level/enemies/looks/*.gd` (create) | Code-built body per enemy family, with procedural idle, tell, hit and death |
| `scripts/level/kit.gd` (modify) | `Kit.model_mesh(path, node_name)`: cached meshes extracted from KayKit glTF scenes |
| `scripts/level/level_builder.gd` (modify) | Themed walls, decor, huts, lanterns, checkpoints and dungeon theme use the KayKit meshes |
| `assets/shaders/toon.gdshader` (modify) | Optional `albedo_tex` uniform: palette texture × albedo tint |
| `export_presets.cfg` (modify) | `exclude_filter` for unused KayKit files; version stays for the release step |
| `CREDITS.md` (modify) | KayKit rows |

---

### Task 1: Model-backed Figure, looks and textured toon

**Files:**
- Modify: `scripts/level/figure.gd`, `assets/shaders/toon.gdshader`, `scripts/level/toon.gd`
- Create: `data/looks.json`; loader `Db.look(id) -> Dictionary` in `scripts/core/db.gd`
- Test: `tests/integration/test_figure_model.gd`

**Interfaces:**
- Produces:
  - `Figure.setup_model(look_id: String, height: float) -> void`
  - `Figure.play(state: String, speed := 1.0) -> void`
  - `Figure.slot(name: String) -> Node3D`, for `"hand_l"`, `"hand_r"`, `"head"`, `"chest"`.
    Returns the KayKit BoneAttachment3D, or `self` for placeholders.
  - `Figure.is_model() -> bool`
  - `Figure.STATES: Dictionary`, mapping state → KayKit clip name (below).
  - `Toon.textured(tex: Texture2D, tint := Color.WHITE, outline := true) -> ShaderMaterial`,
    cached per (tex, tint, outline).
  - `Db.look(id) -> Dictionary`; `{}` if unknown.

**Values:**
- `STATES`:
  - `idle`: Idle; `walk`: Walking_A; `run`: Running_A
  - `jump`: Jump_Idle; `fall`: Jump_Idle; `land`: Jump_Land
  - `dodge`: Dodge_Forward; `block`: Blocking; `block_hit`: Block_Hit
  - `attack_light`: 1H_Melee_Attack_Slice_Horizontal; `attack_heavy`: 2H_Melee_Attack_Chop
  - `throw`: Throw; `aim`: 1H_Ranged_Aiming; `shoot`: 1H_Ranged_Shoot
  - `cast`: Spellcast_Shoot; `cast_hold`: Spellcasting
  - `hurt`: Hit_A; `death`: Death_A; `cheer`: Cheer; `interact`: Interact
  - `sit`: Sit_Floor_Idle; `climb`: Interact (looped); `push`: Walking_C; `crawl`: Walking_C
- Looping states: idle, walk, run, jump, fall, block, aim, cast_hold, sit, climb, push, crawl.
  The others play once, then return to idle unless another state was requested.
- `data/looks.json`: one object per id, with `model` (file stem in
  `assets/models/kaykit/adventurers/`), `hide` (mesh names), `tint` ({mesh name: "#hex"}) and
  optional `idle`.
- Entries:
  - **totoy:** Barbarian. Hide `1H_Axe_Offhand`, `Barbarian_Round_Shield`, `1H_Axe`, `2H_Axe`,
    `Mug`, `Barbarian_Hat`. Tint `Barbarian_Cape` `#c8372d` (red scarf-cape).
  - **nene:** Rogue. Hide every hand-slot weapon and the hood or cape meshes. No tint.
  - **teks:** Mage. Hide the hat and the hand-slot items. Tint the cape mesh `#6b3fa0`.
  - **ermitanyo:** Rogue_Hooded. Hide weapons. Tint the hood and cape `#6b5a45`. Idle `Sit_Floor_Idle`.
  - **tao:** Mage. Keep the hat; tint it `#2b2340`. Hide weapons.
  - **villager_a / villager_b / villager_c:** Knight with the helmet hidden, Barbarian with the
    hat hidden, and Rogue. Hide weapons.
  - Implementers read the exact mesh names from each glb (see Step 3).

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_figure_model.gd`:
  - `test_hero_looks_load`: for "totoy", "nene" and "teks", `setup_model(id, 1.1)` makes a
    Figure with one Skeleton3D and one AnimationPlayer. `is_model()` is true.
  - `test_height_matches`: the merged AABB of the visible skinned meshes parented to the
    skeleton, in Figure space, has height within 0.1 of 1.1, with its bottom within 0.05 of
    y=0. Compute from the scale `setup_model` applied × 2.19, not from global transforms.
  - `test_hidden_parts`: for totoy, `Barbarian_Hat` and `2H_Axe` are not visible, and
    `Barbarian_Cape` is.
  - `test_all_states_have_clips`: for every value in `Figure.STATES`, the AnimationPlayer
    `has_animation` (any library prefix).
  - `test_play_loops_and_returns`: `play("attack_light")`; after the clip length + 0.1 s the
    current animation is the idle clip. `play("run")` keeps looping.
  - `test_unknown_state_falls_back_to_idle`: `play("nope")` plays idle and pushes no error.
  - `test_toon_materials`: every visible MeshInstance3D surface uses a ShaderMaterial whose
    shader is the toon shader, and tinted parts carry their `albedo` tint.
  - `test_slots`: `slot("hand_l")` is a BoneAttachment3D under the skeleton. On a placeholder
    Figure (`setup(color)`), `slot("hand_l") == figure`.
  - `test_crouch_lowers_model_under_crawl_ceiling`: after `set_crouch(true)`, the visual
    height (as in `test_height_matches`) ≤ `Kit.CRAWL_CEILING - 0.05`. `set_crouch(false)`
    restores 1.1.
  - `test_flash_white_reaches_model_meshes`: `Feedback.flash_white(figure)` sets
    `material_overlay` on every visible body mesh, and it is cleared after 0.15 s.
- [ ] **Step 2: Run them; they fail** (`setup_model` doesn't exist).
  - Command: `"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_figure_model.gd -gexit`
- [ ] **Step 3: Implement.**
  - Add `uniform sampler2D albedo_tex : source_color, filter_nearest` and
    `uniform bool use_tex = false` to the toon shader. Base colour =
    `use_tex ? texture(albedo_tex, UV).rgb * albedo.rgb : albedo.rgb`.
  - Write `looks.json` with the real mesh names. List them with a throwaway
    `find_children("*", "MeshInstance3D")` over each glb.
  - In `setup_model`:
    - Instance the glb under `_body`, scaled `height / 2.19`.
    - Replace each surface material with `Toon.textured(original albedo_texture, tint)`.
    - Hide the `hide` meshes.
    - Keep the AnimationPlayer with `process_mode = PROCESS_MODE_PAUSABLE`.
  - `set_crouch` on a model scales `_body.y` so the height fits under the crawl ceiling.
  - `play` resolves the clip by suffix match across the player's libraries.
- [ ] **Step 4: Run the tests; they pass.**
- [ ] **Step 5: Commit:** `feat: model-backed Figure with KayKit looks and textured toon`

### Task 2: Heroes wear their models, props and animations

**Files:**
- Modify: `scripts/level/hero.gd` (`set_hero`), `scripts/level/kits/totoy_kit.gd`,
  `scripts/level/kits/nene_kit.gd`, `scripts/level/kits/teks_kit.gd`
- Create: `scripts/level/hero_props.gd`, `scripts/level/hero_anim.gd`
- Test: `tests/integration/test_hero_art.gd`

**Interfaces:**
- Consumes: Task 1's `Figure.setup_model`, `play` and `slot`.
- Produces:
  - `HeroProps.attach(fig: Figure, id: String) -> Dictionary`, returning
    `{"stick"|"lid"|"slingshot"|"pouch"|"cap"|"cards": Node3D}`. Used by the kits for their
    existing prop logic (lid throw hides and shows `lid`, and so on) and by the lobby.
  - `HeroAnim.state_for(hero: Hero) -> String`: the looping locomotion state from the hero's
    movement state, velocity and flags.
    - Over 4.0 m/s it's `run`; over 0.3 m/s `walk`; otherwise `idle`.
    - It's `jump` when vy > 0.5 in AIR, `fall` when AIR otherwise, and `climb`, `crawl` or
      `push` from the traversal flags.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_hero_art.gd`:
  - `test_each_hero_has_model_and_props`:
    - totoy: `lid` is under `slot("hand_l")` and `stick` under `slot("hand_r")`.
    - nene: `slingshot` is under hand_r and `pouch` under the Figure.
    - teks: `cap` is under head and `cards` under hand_r.
  - `test_set_hero_twice_no_leftover_props`: `set_hero("totoy")`, then `set_hero("teks")`, then
    `set_hero("totoy")`. Exactly one Figure child and one `lid` node exist after a physics
    frame.
  - `test_locomotion_states`: call `HeroAnim.state_for` on a stub hero with the velocities and
    states above (`idle`, `walk`, `run`, `jump`, `fall`).
  - `test_attacks_play_clips`: for each hero, pressing `attack_light` (via `InputEventAction`,
    as in `test_hero_kits.gd`) makes the Figure's current state `attack_light` within 2
    physics frames.
  - `test_kit_props_still_work`: Totoy's lid throw hides `lid` while the thrown lid flies and
    shows it on catch. This existing behaviour is re-pointed at the new node.
- [ ] **Step 2: Run them; they fail.**
- [ ] **Step 3: Implement.**
  - `set_hero` calls `figure.setup_model(id, STAND_HEIGHT)` (with the look id = hero id), then
    `HeroProps.attach`.
  - The kits' current self-built props move into `HeroProps`, with the same shapes and colours
    as now, re-parented to slots and sized for the model's hands.
  - Kits call `hero.figure.play(...)` at the moments they already start each action:
    - light/heavy attack → `attack_light` / `attack_heavy`, with speed = clip length / the
      kit's action time
    - block hold → `block`; timed block → `block_hit`
    - lid throw and card throw → `throw`
    - Nene aim → `aim`, shot → `shoot`
    - Teks cast hold → `cast_hold`, release → `cast`
    - dodge → `dodge`; hurt → `hurt`; death → `death`
  - Hero `_physics_process` sets the locomotion state from `HeroAnim.state_for` when no
    one-shot is playing.
  - Remove Nene's whole-Figure rotation tweens (nene_kit.gd:375-395), because the clips
    replace them.
- [ ] **Step 4: Run the full GUT suite; it passes.** Hero kits and level flow must stay green.
- [ ] **Step 5: Commit:** `feat: heroes wear KayKit models, signature props and animations`

### Task 3: People: NPCs, the Ermitanyo, Tao and the lobby

**Files:**
- Modify: `scripts/level/objects/npc.gd`, `scripts/lobby3d/campfire.gd` (and wherever the
  lobby builds the Ermitanyo and Tao)
- Modify data: the `npc` markers in `data/levels/1-*.json` gain `"look"`. Keep `color` as the
  fallback.
- Test: `tests/integration/test_people_art.gd`

**Interfaces:**
- Consumes: `Figure.setup_model`, `HeroProps.attach`, `Db.look`.
- NPC marker `look`:
  - The Ermitanyo uses `"ermitanyo"`.
  - Each other villager uses one of `villager_a/b/c`, cycling through them in marker order.
  - Unknown or missing looks fall back to the placeholder `setup(color)`.

- [ ] **Step 1: Write the failing tests:**
  - `test_npc_uses_look`: a level with an `npc` marker whose look is "villager_a" gives a model
    Figure. A marker without a look gives a placeholder.
  - `test_lobby_heroes_sit`: each lobby hero seat's Figure is a model playing `sit`, with its
    props attached.
  - `test_lobby_seat_idle_plays_while_paused`:
    - With `get_tree().paused = true`, the lobby's animation players advance (the lobby
      root's process mode is ALWAYS or the players are set to ALWAYS).
    - In a level, a paused tree freezes the hero's AnimationPlayer: the position is unchanged
      after 0.3 s.
  - `test_ermitanyo_and_tao_models`: the lobby's Ermitanyo and Tao Figures use their looks.
- [ ] **Step 2: Run; they fail.**
- [ ] **Step 3: Implement.**
  - When the lobby stands a hero up (it currently tweens the scale), the hero plays `idle`
    while standing.
  - On selection the hero plays `cheer`, then `idle`.
- [ ] **Step 4: Full GUT passes.**
- [ ] **Step 5: Commit:** `feat: villagers, Ermitanyo, Tao and lobby heroes use KayKit models`

### Task 4: Code-built folklore enemies

**Files:**
- Create: `scripts/level/enemies/looks/enemy_look.gd` (base class `EnemyLook extends Node3D`)
  and one file per family: `imp_look.gd`, `husk_look.gd`, `bat_look.gd`, `wisp_look.gd`,
  `nest_look.gd`, `aswang_look.gd`
- Modify: `scripts/level/enemies/enemy.gd`, `bat.gd`, `wisp.gd`, `spirit_nest.gd`, `aswang.gd`,
  `shadow_double.gd`. Each builds its body through its look instead of the capsule Figure.
- Test: `tests/integration/test_enemy_looks.gd`

**Interfaces:**
- `EnemyLook`:
  - `build(def: Dictionary, height: float) -> void`
  - `body() -> Node3D`: same contract as `Figure.body()`, so `Enemy._collect_meshes` and the
    flashes keep working.
  - `idle(delta)`, `tell(on: bool)`, `hit()`, `die(time: float)`
- Animation is procedural with Tween/time: bob, sway, lean.
  - `tell(true)`: a lean-back plus raise of 0.15 m and the existing wind-up colour flash.
  - `hit()`: squash to scale (1.15, 0.8, 1.15) and back in 0.12 s.
  - `die(t)`: sink and shrink to 0 over `t`.
- **Shapes** use toon primitives and outlines, in the enemy def's colour plus a dark accent:
  - **imp:** a hunched small body, oversized head with two horn cones, long ears and glowing
    emissive eyes (`#ffcc55`).
  - **root husk:** a wide lumpy trunk built from 3 stacked capsules with bark tint and 4 root
    "legs" (bent cylinders). It has a hollow mouth (dark box) and moss tufts.
    - **Elite:** ×1.3 scale and a red-ember emissive crack band.
  - **shadow bat:** a body sphere with two flapping wing quads (sine flap at 8 Hz) and red
    eyes.
  - **lantern wisp:** an emissive core sphere, a translucent outer shell and a 3-particle
    ember trail (CPUParticles3D). It keeps its current light.
  - **spirit nest:** a twisted cone of interlocking roots, with a pulsing emissive heart.
  - **Aswang:**
    - A tall gaunt torso (2 m), long arms with claw cones and a hunched neck.
    - The head has long hair (a stack of dark planes) and red eyes.
    - Two bat-wing fans (quads on pivots) spread during the dive tell and fold at rest.
    - Shadow doubles use the same look with the existing double tint and transparency.
- Every look keeps the enemy's existing node names that tests or code look up (`EliteLabel`,
  hurtbox, and so on). Only the visual Figure is replaced.

- [ ] **Step 1: Write the failing tests:**
  - `test_each_enemy_builds_look`: for every id in `data/enemies.json`, spawning the enemy
    gives `body()` with at least 4 MeshInstance3D, all with toon materials.
  - `test_tell_moves_body`: `tell(true)` raises `body().position.y` by 0.15 ± 0.02 within the
    tell tween.
  - `test_hit_flash_still_white`: hitting a forest_imp sets `material_overlay` on its meshes,
    as polish Task 2 did.
  - `test_aswang_wings_spread_on_dive_tell`: the wing pivots' rotation changes during the dive
    wind-up and returns after.
  - `test_existing_enemy_roster_green`: no new code; the existing `test_enemy_roster.gd` and
    `test_aswang.gd` stay green.
- [ ] **Step 2: Run; they fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Full GUT passes.**
- [ ] **Step 5: Commit:** `feat: code-built folklore enemies and Aswang`

### Task 5: World dressing with KayKit pieces

**Files:**
- Modify: `scripts/level/kit.gd`, `scripts/level/level_builder.gd`, and the object scripts
  for checkpoint, chest, gate, lantern post and brazier (visual node only)
- Test: `tests/integration/test_world_art.gd`, plus `tests/integration/test_level_builder.gd`
  (stays green)

**Interfaces:**
- `Kit.model_mesh(rel: String, mesh_node := "") -> Mesh`:
  - Loads `res://assets/models/kaykit/<rel>` (a `.gltf` scene) and returns the first or named
    MeshInstance3D's mesh.
  - Its materials are replaced with `Toon.textured(...)` using the forest night palette tint.
  - Cached per (rel, mesh_node). Unknown → `null` with no error; callers fall back to the
    placeholder mesh.
- **Mapping:** keep collision, change only the visuals. Halloween meshes are tinted by
  multiplying the palette texture by the tint.
  - **Forest wall-cell trees:** `halloween/tree_pine_yellow_{large,medium,small}.gltf` tinted
    `#3c6b47` (green night pines), with `tree_dead_*` mixed in for 1 in 5. Same seeded
    placement as `tree_transforms`. Batched by mesh as MultiMesh.
  - **Rock faces / stone walls:** keep the code meshes, re-tinted.
  - **Lantern posts:** `halloween/post_lantern.gltf`, keeping the existing light and emission
    on the lantern part.
  - **Standing lanterns (decor):** `lantern_standing`.
  - **Checkpoints:** `halloween/shrine_candles.gltf` (lit = emissive candles).
  - **Hamlet fences** (new decor marker type `fence`, optional `dir`): `fence`, `fence_broken`.
  - **Graves** near the 1-D approach (decor marker `grave`): `grave_A`, `gravestone`.
  - **Huts:** code-built.
    - Walls are a box with a plank tint and a dark door quad on the `facing` side.
    - The roof is a 4-sided pyramid ("nipa" thatch) in tint `#8a7a4a`, overhanging by 0.2 m.
    - Same footprint and the same `make_hut_body` collision.
  - **Shrine theme (1-D and 1-B), walls and floors:** `dungeon/wall.gltf`, `wall_corner`,
    `floor_tile_large` and `stairs` where a ramp is. Use the closest names in the folder and
    record the choice in the commit message.
  - **Chest:** `dungeon/chest.gltf`, with the lid opening by rotation if it is a separate mesh;
    otherwise swap to the open variant.
  - **Gate:** `dungeon/wall_gated`, or a bars piece moved by the existing gate motion.
  - **Brazier:** `dungeon/torch` or `candle_triple`, plus the existing fire light.
- Add the 2 new decor marker types (`fence`, `grave`) to 1-1,
  1-4 and 1-D, matching each level's notes. Keep `LayoutValidator` passing: decor markers must
  sit on in-grid cells; there are no gameplay rules for them.

- [ ] **Step 1: Write the failing tests:**
  - `test_model_mesh_loads_and_caches`: `Kit.model_mesh("halloween/tree_pine_yellow_large.gltf")`
    returns a Mesh, and the same object the second time. A bad path returns null with no
    error.
  - `test_forest_walls_use_pines`: building 1-1, the builder's computed groups include keys for
    the pine meshes (via a `LevelBuilder.last_groups` debug accessor, or by checking
    MultiMeshInstance3D names and instance_count), and no `tree_canopy` group remains.
  - `test_hut_visual_has_roof`: a 1-4 hut node has a child named `Roof`. Its collision is
    unchanged (the existing `test_hut_has_collision` stays).
  - `test_checkpoint_shrine_mesh`: a checkpoint has a visual node using the shrine mesh, and
    the activation emissive switches on when reached.
  - `test_world1_validates`: the existing World 1 validation stays green with the new decor
    markers.
- [ ] **Step 2: Run; they fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Full GUT passes, and the controller's smoke run passes.**
- [ ] **Step 5: Commit:** `feat: World 1 dressed with KayKit pines, lanterns, shrines, dungeon pieces and huts`

### Task 6: Export size, credits and verification (controller)

- [ ] Add `exclude_filter` to both presets so only the referenced KayKit files ship. Then
  confirm with an export, using the release CI flow or local templates if installed, that the
  `.pck` is under 25 MiB and the web total is under 60 MB.
- [ ] Add the KayKit rows to `CREDITS.md`. Mention `tools/fetch_models.sh` beside
  `fetch_assets.sh`.
- [ ] `--import`, full GUT (all pass), smoke (every entry ok).
- [ ] Screenshots with `tools/dev/shot_near.gd`:
  - the lobby
  - 1-1 with the three heroes (hero per run)
  - an imp fight
  - the 1-4 hamlet with huts and villagers
  - the 1-D shrine interior
  - the Aswang
- [ ] Look at each screenshot: models upright and the right size, no pink or missing
  materials, outlines present, nothing poking through crawl ceilings.
- [ ] Report to the owner. Release only on their word.
