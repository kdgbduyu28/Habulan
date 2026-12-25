# Adding a world

A world is a **pack**: `scripts/worlds/worldN.gd` (extends `WorldPack`), its own scripts in `scripts/worlds/wN/`, its data in
`data/wN/*.json` (merged into the main tables by `Db`) and its levels in `data/levels/N-*.json`. Shared files should not need
edits. If one does, keep it to a few lines and say so.

## Where things live
| Thing | File |
|---|---|
| Level JSON parsing, marker lists | `scripts/core/level_layout.gd` |
| Can every hero finish it? | `scripts/core/puzzle_solver.gd` (fixpoint), `scripts/core/layout_validator.gd` (rules) |
| Building geometry, decor, objects | `scripts/level/level_builder.gd` |
| Running a level, quests, falls, encounters | `scripts/level/level.gd` |
| Hero body and rides | `scripts/level/hero.gd`, `hero_traversal.gd` (`start_ride(path, seconds, land)`) |
| Enemy base; examples | `scripts/level/enemies/enemy.gd`; `tunnel_brute.gd`, `bat.gd` (flier), `wisp.gd` (ranged) |
| Boss examples | `scripts/worlds/w3/tikbalang.gd`, `scripts/level/enemies/duwende_king.gd` + pure `*Brain` in core |
| Code-built bodies | `EnemyLook` (`_box`, `_sphere`, `_cone`, `_capsule`, `_cylinder`, `_eye`, `_pivot`) and `MeshPen` (`tube`, `box`, `blob`, `quad`, `flat_tri`) |
| Colours, sky, fog, sound beds, plants of a place | a mood (`WorldPack.moods()`) |
| What fills the distance behind the walls | the mood's `"far"`: a plant name, or `"none"` for bare hills |
| Effects a boss or hazard draws in a new kind of material | `WorldPack.warm_effects()`, so the first one doesn't freeze a browser |
| Drawing levels as text | `tools/dev/world_map_kit.py`; `make_world2.py`, `make_world3.py` are examples |

## Pack hooks (WorldPack; World 3 uses nearly all of them)
Themes, moods, object / decor types, `make_object`, `make_decor`, `make_enemy(brain)`, `make_look`, landmarks, plants, `voices`,
`sounds` (event -> number of takes), `tells` (windup arrows), `speaker_tags`, `busy_states` (NPCs refuse to talk), `clear_grants`
(level -> key item), `playtime` (level -> [min, max] minutes), `source_types` / `sink_types` (puzzle wiring), `item_routes` +
`hops` + `overrides` (what the solver may use), `check` (extra level rules), `activate`, `on_level_ready(level)`.
A villager gets their own colours from `data/wN/looks.json` (a base model + a `palette` of texture tiles, hair is `tile:1,0` on
the Knight and Rogue) and a face from `tools/dev/shot_portraits.gd -- --test-save --missing`.

## Level facts
- Cells are 2 m; heights are 1 m steps. A hero walks up 1, jumps to about 1.3 m, never needs a gap jump.
- `#` wall, `.^=%@` floors at h0..h4, `~` water, space is a pit, `bBdDoO` plank bridges.
- Reach grows by walking (rise <= 1), `hops` (bounce, lift, item routes) and `overrides` (cells that appear).
- Order: `make_worldN.py` -> `shape_level.py` -> `png_gray.py` (hills, outdoor levels only) -> tests.
- Hills PNGs must be imported as **Image**: copy the `.import` settings of `data/levels/2-1_height.png.import`.
- `extras_required` and `hints_required` stay true. Encounter gates count as open for the solver.
- Solid decor stands on wall cells only. NPCs, chests, enemies stand on floor.

## Numbers and names already taken
Main quests: World 3 m13-m18, World 4 m19-m24, World 5 m25-m30, World 6 m31-m36; side quests `s_*`, regional `r_*`, trial `t_worldN`.
Level seeds N101..N606. `make_worldN.py` also holds `PLANS` (shape_level.py), `OPEN_DECOR` and `SOLID_DECOR`.

## Gotchas
- A freed object equals `null`: decide first, free after.
- A dev script run with `-s` must load game scripts after `await process_frame` (the autoloads don't exist before that).
- GDScript 4 rejects members that shadow native ones. After adding a `class_name`, run `Godot --headless --path . --import`.
- Only characters in the game font (Lilita One) may appear in text: browsers have no fallback font.
- Every enemy or boss tell needs something to see. Add new effects to `Feedback.warm_up` or browsers freeze on first use.
- Never change a dictionary that came from `Db`; duplicate it.
- A killed boss must undo what it changed in the arena; so must a hero's respawn.
- Main quests chain with `requires` and `auto_accept`; each needs `quest_<id>_given` and `_claimed` dialogue.
- A folklore page, npc, quest item or chest id must exist in the data tables or a test fails.

## Checks
- `Godot --headless --path . -s tools/dev/check_levels.gd -- N-1 N-2 ...`: what the validator says, and minutes (a second or two).
- `tools/test.sh [files]`: all tests, or just those; `TEST_JOBS=3` when others are running theirs.
- `SMOKE_ONLY="level=N-" tools/smoke.sh`: this world's scenes, headless.
- `tools/walk.sh [hero] [levels]`: a bot walks every level with real collision and prints where it gets stuck (a minute and a half for all 36).
- `tools/fight.sh N-B:totoy N-B:nene N-B:teks`: a bot fights the boss with a player's buttons, no upgrades and a 0.27 s reaction (half a minute for all 18 fights). Each hero should win within three tries; "nobody won" means a stalemate. `FIGHT_ARGS=--trace` prints every hit it took, `--watch` what it was doing. A hazard it can't know about needs a line in `_danger()`.
- A boss that doesn't start in the middle of its arena needs `"middle": [col, row]` on its marker; everything it does is measured from there.
- Every way to be hurt needs a line in `data/tips.json` (`FallTips`): it is what the dark screen says after a fall.
- `tools/dev/economy_table.py`: enemy health, player level against recommended level, and gold, level by level. `tests/integration/test_campaign_run.gd` plays a save through the whole story.
- `tools/dev/shot_foe.gd` (an enemy or boss in forced states: does it stand out in its arena?) and `shot_ui.gd` (camp, menus, `--ending`).
- `tools/dev/add_ledge.py`: a come-back treasure ledge in a finished level (`hook`, `sigil_root`, `echo_door`).
- `tools/dev/shot_open.gd`: what a player sees first in each level, opening talk included.
- `tools/dev/shot_tour.gd` (pictures of a level), then `tools/dev/montage.gd` to see several at once.
- `tools/dev/playtime_table.gd` (minutes for every hero).
