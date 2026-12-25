> Out of date: notes from building the 3D foundation (v0.2.0), kept for history.

# Plan 1 (3D foundation): follow-ups

Status 2026-11-26: Tasks 1–14 are written and reviewed on branch `habulan-3d`. **Nothing has been run yet.** Task 15 (import → GUT → smoke → desktop play-through) is the next step, and it runs when the owner asks.

## Expect during the first run (Task 15)
- ~~Kept-for-Plan-3 tests (test_data hero/powerups, test_rules, test_loot, test_save hero parts) read the old 2D hero data shape and will fail until Plan 3 rewrites the lobby and economy.~~ Done in Plan 3 Task 1 (deleted or rewritten).
- Visual checks: toon brightness (light divided by PI), outline cracks on box pieces, camera sign conventions, ramp winding.
- ~~Add a Hitbox integration test (fire, one hit per hurtbox, an already-overlapping target).~~ Done (`tests/integration/test_hitbox.gd`).

## Deferred minors (fix when convenient)
- ~~Lid throw ignores walls and can hit imps behind them.~~ Done in Plan 2 Task 3 (the lid raycasts the world on both legs). Props don't crouch with the figure. The corridor camera_volume covers 1 cell. The spring arm uses a ray, not a sphere.
- ~~Crawl lids (top 1.1 m) are ledge-climbable. Add them to group `no_ledge`.~~ Done in Plan 2 Task 1.
- ~~Crawl exit pops the camera pitch, which can be stale if the crawl started while locked on.~~ Done (pitch captured on crawl entry).
- ~~Ladder grab `dot > 0.7` still passes an exact 45° diagonal; raise it to 0.75.~~ Done in Plan 2 Task 1.
- ~~On hybrid touch laptops, mouse input stays suppressed after a touch until a key is pressed.~~ Done (a non-emulated mouse event clears touch mode).
- ~~Validator: a ladder as the source doesn't allow a step to top+1 or below base; ladder-to-ladder uses raw h when base ≠ 0; a marker outside the grid reports two errors.~~ Done in the polish pass (Task 5).
- ~~The ladder mesh ignores `dir` (fine while every ladder faces north).~~ Done in the polish pass (Task 5). Pushable blocks only enter `floor` cells.
- ~~Vitals: `damage(0)` deals 1, and there are no guards against negative values.~~ Done.
- ~~LockOn.toggle has no null-hero guard.~~ Done. Targeting has no tests for invisible targets, the out-of-cone edge, or cycling past dead targets.
- ~~Totoy: `_lid` null check should use is_instance_valid; the lid returns to a dead hero; heavy() works while guarding.~~ Done. Still open: the guard pose isn't reapplied after a move.
- ~~Enemy hitbox stays live about 2 ticks past the attack; re-stagger restarts the timer.~~ Done.
- ~~No touch pause button (Plan 3 HUD); the dev picker (Plan 2 Task 12) is reachable only through the pause menu. The heart quarter-fill proportions are uneven.~~ Done in Plan 3 Task 10 (64 px touch pause top right; hearts fill by area). The dev picker is gone: main boots the lobby and the dev rooms are on the world map.
- ~~hero.gd is about 600 lines. Split ledge/ladder/push into helpers in Plan 2.~~ Done in Plan 2 Task 1 (`hero_traversal.gd`).

## Plan 2 (heroes, puzzles, enemies): new deferred minors
Status 2026-11-26: Plan 2 Tasks 1–12 are written on `habulan-3d`; nothing run yet (Task 13).
- ~~The solver's range check is Euclidean and ignores walls and closed gates, while projectiles and the lid stop at them in play. dev-puzzles keeps line of sight by hand; a line-of-sight check would make "solvable" exact.~~ Done in the polish pass (Task 4): ranged sources need grid line of sight (`PuzzleSolver.sees`), and a target on a wall cell is out of ranged reach. Six World 1 switches sat inside wall cells (unhittable by any shot in play) and were moved onto floor cells (1-D's pillar became an h1 floor).
- The navmesh is baked from Geometry only: gates, barriers, blocks and the spirit nest are not carved out, so chasers can path into a closed gate and slide along it.
- ~~Teks's card fan sends every card as its own Projectile, so a point-blank fan can land several cards on one enemy.~~ Done (cards of one fan share a hit set).
- ~~Gust hits every enemy-side Hurtbox in its cone, so it also triggers switches (source "spell") and lights nothing.~~ Done in the polish pass (Task 5). API: `PuzzleLogic.GUST` ("gust") is a pseudo-source; `Switch.take_hit` checks `PuzzleLogic.switch_source(source, element)`, so a gust counts only on a switch whose `accepts` lists "gust" (never by default). For switches the solver reads a hero's "spell" source as the spark, and "gust" as that same hero's spell out to `PuzzleSolver.GUST_RANGE` (2 cells). Gust still lights nothing.
- ~~Checkpoints refill Teks's focus but not hearts (respawn refills both).~~ Done in the polish pass (Task 5): the first touch of a checkpoint heals 1 heart (`Level.CHECKPOINT_HEAL`); focus still refills on every touch.
- ~~A light block pushed into a corner in dev-puzzles room 2 stays stuck until death or "Restart level".~~ Done in the polish pass (Task 3): hold Interact 1.5 s on a pushed block to send it home.
- The plain (Plan 1) exit check now walks `trail` hidden platforms (always solid) as floor.
- New scripts have no `.uid` files yet; the Task 13 import makes them.

## Plan 2 parked (2026-11-26)
- ~~LockOn `_scan_new_lockables` connects `windup_started` only for nodes in "lockable" at scan time.~~ Done (also connects "enemies").
- ~~The elite husk's second swing lands inside the hero's invulnerability.~~ Done (second windup is now 0.7 s).
- Test timing margins to watch on the first run: test_held_cast_through_dodge_does_not_recast, test_nene_held_aim_through_dodge_no_tap_shot, test_imp_paths_around_wall, test_wisp_sinks_during_recover.

## Plan 3 parked (2026-11-27)
- ~~The Aswang's `loot: {heart_container: 1}` drops a marker-less Pickup, so it isn't one-time through `save.opened`.~~ Done in Plan 4 Task 5: the boss drops nothing; the arena's `heart` and `key_item` (spirit_lantern) markers are held back (`hidden_until_boss`) until it dies, so both are one-time through `save.opened`.
- ~~A chest counts as opened when it opens; leaving before collecting its spill loses that loot on replays.~~ Done in the polish pass (Task 3): spills still lying are banked on clear, quit and death respawn (`Level.bank_spills`). Killing the app before then still loses them.
- Plan 3 Tasks 7–12 (written, not run): ~~the `shake` setting is stored but nothing shakes the camera yet~~ (done in the polish pass, Task 2). The boss "silhouette" on closed worlds is a dark 2D shape, not a 3D primitive. A chest's spill that isn't picked up before the app is killed is lost on resume (the chest resumes open and empty). Ward salt also absorbs hits while Teks's own ward is up (the salt is spent first). Story difficulty slows enemy wind-ups only (not the nest's pulse or the hero's kit). The lobby's 3D pick raycast and the new HUD/compass/quick chips need a visual check on a phone.
