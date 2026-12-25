> Out of date: this is about the old 2D game, replaced by the 3D one in v0.2.0.

# World 1 — follow-ups after the build (2026-11-23)

Everything below was written but **never run**: no Godot, no tests, no smoke. Task 15 of
`docs/superpowers/plans/2026-11-23-habulan-world-1.md` is the verification pass:
cutter → `--import` → GUT → smoke → web build + play-through.

## Check during the first play-through
- Gap fall in 1-1 costs one life and respawns at the checkpoint.
- A 1-2 arena on a 20:9 (≈1600 px) view; enemies spawn just off-screen.
- 1-3 Matriarch trigger at 1280 wide; 1-B: pre-boss dialogue, Queen phase 2, chest, clear.
- Continue after game over; Back and app focus-out on Android; pause menu with keyboard only.
- Cut sprites: faint light rim from the flood-fill fringe on dark backgrounds.
- Drop-through a one-way platform: the head must not snag the slab when the 0.3 s exception ends.
- Queen roar tint vs. hit flash.
- Totoy vs. the hovering Queen: standing tsinelas barely reach her (jump-shooting may be required).
- `tools/smoke.sh` now fails on engine `ERROR:` lines; benign shutdown lines (leaked RIDs,
  resources in use at exit) may need an entry in `SMOKE_ALLOW_ERRORS`.

## Decide after the playtest
- **Stage length:** the review estimates 1.5–2.5 min for 1-1…1-3 (spec target 3–5 min). Add a
  third arena or more trigger spawns (data only).
- 1-3 trigger spawns at x 6500/6800 fire inside the arena before the Matriarch; consider moving
  them to ~5400.
- All balance numbers (HP, damage, cooldowns, prices, XP pace).

## Small code polish (can wait)
- Loot: no unit test for the short-pool clamp in `LootRoller._roll_affixes`; quest item rewards
  draw from the rng before LootRoller (seed-order coupling).
- Cutter: `_near_white` compares floats; use 8-bit ints.
- Hero: drop-through leaves `_coyote` at 0.1; an unknown `--stage=` id builds an empty layout
  (dev only); a reused touch index overwrites without releasing the old action.
- Projectiles: hero shots are `monitorable` needlessly; a rising top can pass through a one-way
  platform; `_bounce_off_view` ignores camera zoom (none is used).
- Spawner: `restart_current_wave` in the gap between waves re-runs the cleared wave; a flier
  `ground` spawn uses `rise()`; spawns set `position`, not `global_position`.
- `Display.setting("particles")` is only read by the lobby fire.
- In-flight shockwaves and projectiles aren't cleared on boss or hero death.
- Lobby: HeroCard has no focus indicator; the world map focuses 1-1 instead of the first
  uncleared stage; integer-division warning in `LobbyMath.format_time`.
- Dead `if l == null` in `test_all_world1_layouts_parse`.

## Release (Task 16, after the owner says go)
- Bump `export_presets.cfg` version name/code (still 0.1.0 / 1) to match `project.godot` 0.2.0.
- Owner images: save the lobby mock, world map and app icon into `docs/concept/` as
  `lobby.*`, `worlds.*`, `icon.*`. Then measure and add cutter `extra` entries for the 30 stage
  card pictures (`assets/sprites/stages/<id>.png`, picture area only) and the icon (crop inside
  the rounded border → 1024 `icon.png`, Android 192 + adaptive 432, web 144/180/512), and point
  `config/icon` and the export presets at them.
