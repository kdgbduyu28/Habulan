# Habulan 3D — Polish pass (before art) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Make World 1 feel good to play with the placeholder art. The game gets combat
feedback (sound, hit-stop, shake, sparks), music in levels, the known gameplay gaps closed
(hut collision, the Aswang's damage to Nene, stuck blocks, lost chest loot), and an exact
line-of-sight check in the solver.

The owner chose "polish first, no Blender", so there is no new art and no downloads. Only
the sounds already in `assets/audio/` are used.

**Spec:** `docs/superpowers/specs/2026-11-26-habulan-3d-adventure-design.md` (Combat: "every
attack is readable… a wind-up animation, a sound and a movement cue. Every audio cue also has
a visual equivalent"; Accessibility: reduced camera shake, vibration).

## Global Constraints

The constraints from Plans 1–4 still apply. Implementers don't run Godot; the controller runs
GUT, smoke and screenshots afterwards. One local commit per task, with the trailer
`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never push or tag.

- **Sounds:** use only the files in `assets/audio/sfx/` and `assets/audio/music/`. Map new
  game events in `Audio.SFX_MAP`.
  - Variety comes from per-play pitch: `Audio.sfx(name, pitch := 1.0)` gains a pitch
    argument, with random jitter of ±0.08 unless the call says otherwise.
- **Volume:** no sound plays more than once per 0.05 s (`MIN_GAP` is kept). Footsteps play at
  most every 0.32 s while running and every 0.45 s while walking.
- **Hit-stop:** `Engine.time_scale` drops to 0.05 for **0.05 s** of real time on a melee hit
  that the hero lands, and for **0.08 s** on a timed block. It never stacks, and is skipped
  while the tree is paused.
- **Camera shake:** only when `settings.shake` is set.
  - Amplitude 0.08 m on heavy hits the hero lands, 0.15 m when the hero is hurt, 0.25 m when
    the Aswang dive hits.
  - Each shake decays over 0.25 s and is applied to the camera offset, never to the spring
    arm.
- **Sparks:** a `CPUParticles3D` one-shot burst of 8 particles over 0.25 s in the hit's
  colour: white for melee, gold for the lid, orange for spark, purple for spells. It must be
  Compatibility-safe, so no GPUParticles.

## Tasks

### Task 1: Combat and world sounds, music

- **Hero sounds:**
  - Light swing `slash`, heavy `slash2` (pitch 0.85).
  - Lid throw `skill`, lid catch `pickup` (pitch 1.3).
  - Nene shot `shoot`, Teks card `shoot` (pitch 1.25).
  - Spells `skill` with pitch per spell: reveal 0.8, spark 1.2, gust 0.9, ward 0.7.
  - Dodge `dodge`; block `hit` (pitch 0.7); timed block `hit` (pitch 1.4) plus `door` (pitch 1.6).
  - Hurt `slash` (pitch 0.6); death `ui_error`.
  - Footsteps `step`.
- **Enemy sounds:**
  - Wind-up tell `skill` (pitch 0.6); the Aswang screech is `skill` (pitch 0.45) plus
    `slash2` (pitch 0.5).
  - Hit taken `hit`; death `slash2` (pitch 0.8).
- **World sounds:**
  - Pickup `pickup`, gold `coins`, chest `chest`, checkpoint `door`.
  - Gate open or close `door` (pitch 0.8); lantern post lit `potion`.
  - Quest done `level_up`; folklore page `page`.
- **Music:** levels play `dungeon` (the stage track) and the lobby plays `overworld`, using the
  existing crossfade. Music stays off in headless runs.
- **Tests** (`test_audio.gd`, unit, with no playback):
  - `test_sfx_map_has_every_event`: every event name used in `scripts/` resolves to an
    existing file. Grep the call sites in the test.
  - `test_footstep_cadence`: a pure helper `Footsteps.due(t_since, running) -> bool`.
- **Commit:** `feat: combat, world and footstep sounds; level music`

### Task 2: Hit-stop, camera shake, sparks, hurt flash

- `scripts/level/feedback.gd` is an autoload-free node owned by Level, with:
  - `hit_stop(seconds)`
  - `shake(amplitude)`
  - `sparks(pos, colour)`
  - `hurt_flash()`: a red edge vignette, ColorRect with a shader, 0.25 s.
- Kits and enemies call it through `Level`, so tests can use a Level without a Feedback node.
- When the hero lands a hit, the target flashes white for one frame. This visual equivalent
  of the hit sound goes on every Enemy and on puzzle Hurtboxes.
- **Tests:**
  - `test_feedback.gd`:
    - `test_hit_stop_restores_time_scale`
    - `test_hit_stop_never_stacks`
    - `test_shake_respects_setting`
    - `test_sparks_free_themselves`
- **Commit:** `feat: hit-stop, camera shake, sparks and hurt flash`

### Task 3: Gameplay gaps

- **Huts:** a `hut` marker builds a StaticBody3D box over its footprint, on the world and
  camera_block layers.
  - Validator: every cell a hut covers must be a `wall` cell (error
    `"hut '<id>' covers walkable cell [c, r]"`).
  - Fix any World 1 layout this breaks, by moving the hut onto wall cells and keeping the
    look.
- **Aswang balance:** dive `damage_q` goes from 4 to **3** for the real body, and doubles go
  from 2 to **2** (unchanged). Nene then survives 3 dives from full, Totoy 5 and Teks 4.
  Update the 1-B `notes` balance line and the aswang tests.
- **Stuck blocks:** holding `interact` for **1.5 s** on a pushable block that has been pushed
  at least once returns it to its home cell, with a fade out and in. It refuses if the home
  cell is occupied. The prompt shows "Hold: reset block" after the first push.
- **Chest loot:** when a level run ends (clear, quit or death respawn), every spilled
  `Pickup` still lying in the level is collected into the result first. That way an opened
  chest never loses its loot.
- **Tests:**
  - `test_level_builder.gd::test_hut_has_collision`
  - `test_layout_validator.gd::test_hut_on_floor_rejected`
  - `test_puzzle_objects.gd::test_block_hold_reset`
  - `test_puzzle_objects.gd::test_block_reset_refuses_when_home_blocked`
  - `test_level_result.gd::test_uncollected_spill_banked_on_quit`
  - `test_aswang.gd::test_nene_survives_three_dives`
- **Commit:** `fix: hut collision, Aswang dive damage, block reset, spill banking`

### Task 4: Exact line of sight in the solver

- `PuzzleSolver`'s range checks for switches, seed spots, ignite and wood (the `shot`, `lid`,
  `spell` and `card` sources) also require **grid line of sight**.
  - Walk the cells on the line between the two cell centres (supercover / Bresenham).
  - The line is blocked by a `wall` cell, or a closed gate or unbroken barrier cell, whose
    height is above the higher of the two endpoints' floor heights + 1.
  - Void, water, bridges and lower floors don't block.
  - Melee (range 1) is unaffected.
- Validate every level in `data/levels/` with the new rule and fix any that now fail
  (dev rooms, fixtures, World 1). Keep each level's intent, for example moving a switch so it
  can be seen.
- **Tests:** `test_puzzle_solver.gd`:
  - `test_wall_blocks_shot`
  - `test_low_wall_does_not_block_from_cliff`
  - `test_closed_gate_blocks_until_open`
  - `test_void_does_not_block`
  - `test_world1.gd` stays green.
- Strike the solver line in `docs/plan1-followups.md`.
- **Commit:** `feat: line of sight in the puzzle solver`

### Task 5: Leftovers

- **Ladder mesh:** honours `dir` (n/e/s/w).
- **Validator:**
  - A ladder as the source allows a step to top+1 or below base.
  - Ladder to ladder uses base + h.
  - A marker outside the grid reports one error, not two.
- **Gust:** doesn't trigger switches unless the switch's `accepts` lists `"gust"`. This
  needs a new pseudo-source; the solver maps Teks's `spell` source to spark only for switches.
  - Document this in the API notes in `docs/plan1-followups.md`.
- **Checkpoints:** a checkpoint reached for the first time heals 1 heart (4 quarters).
  Re-touching it doesn't. (Respawn already heals to full.)
- **Tests** for each change in the matching existing test files.
- Update `docs/plan1-followups.md`: strike what's done.
- **Commit:** `fix: ladder dir, validator ladder steps, gust vs switches, checkpoint heal`

### Task 6: Verification (controller)

- [ ] `--import`, GUT (all pass), and smoke (every entry ok).
- [ ] Screenshots of a fight (sparks visible) and of a 1-4 hut, using `tools/dev/`.
- [ ] Report to the owner. Release only on their word.
