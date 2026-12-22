# Habulan World 2: Duwende Village (design)

Approved in chat on 2026-12-22 ("Build all of World 2"). Built whole on `feat/world2`; the live game
does not change until the owner says to release.

## Intent
Give players who beat the Aswang a second world that feels different: the heroes are shrunk to duwende
size, underground, in warm light, among everyday things that are now enormous. Player levels 5-8.

## Goals
- Six levels: 2-1 Giant Root Arch, 2-2 Mushroom Field, 2-3 Hidden Market, 2-4 Crystal Burrows,
  2-D Buried Workshop, 2-B Duwende King.
- Any hero can finish every level. Each level hides at least one extra per hero.
- World 2 opens when 1-B is cleared; each level opens the next.
- Beating the King gives the Burrow Charm: cheaper, longer dodge for every hero, and root tunnels open,
  including new ones in World 1.
- Code-built art only (MeshPen, toon primitives, KayKit pieces already in the repo).

Not in this batch: the bible's root-tunnel race, new music, worlds 3-6.

## Approaches
Whole world in one release (picked), or 2-1 and 2-2 first. The owner picked the whole world.

## New things in levels
| Marker | What it does |
|---|---|
| `bounce` (`to`) | A springy mushroom cap: throws the hero in an arc that lands on the `to` cell. Any hero. |
| `tool` (`look`, `name`) | Touch to collect; stays on for the run. A puzzle source: stolen tools, lift crystals. |
| `lift` (`to`) | Crystal lift. Once every linked source is on, stepping on carries the hero to `to`, and back. |
| `conveyor` (`cells`, `dir`, `speed`) | Drags whoever stands on it. Slower than a run, so it never blocks. |
| `roller` (`to`, `speed`) | A gear that rolls between two cells and hurts on touch. |
| `glowbug` (`quest`) | Runs from the hero; touch it to catch it. |
| `root_tunnel` (`to` = other tunnel's id) | Needs the Burrow Charm. Interact to come out of the other end. |

Decor: giant mushroom, crystal cluster, acorn, slipper (tsinelas), spoon, matchbox, thread spool, stall,
duwende house, root arch, music box.

Theme `burrow`: earth floors, packed-earth and root walls, a root-woven roof, no moon. Moods: `burrow`
(amber), `mushroom` (teal), `crystal` (violet), `workshop` (forge orange).

## Enemies
- **Burrow mite**: small, quick, weak, comes in groups.
- **Crystal beetle**: its shell shrugs off most of a hit from the front. Go behind it, stagger it, or hit hard.
- **Decoy spirit**: two false copies beside it. Any hit pops a copy; the real one casts a shadow.
- **Tunnel brute**: paws the ground, then charges in a straight line. Hitting a wall stuns it.
- **Tin soldier**: wind-up construct made by the King.
- **Workshop Core** (mini-boss): sealed while its constructs fight, open for a few seconds after each wave.

## Duwende King
700 hp, big hammer and gold lantern, crystal pack on his back. The pack takes triple damage and is exposed
while he recovers from a big attack; a hit to his front does a quarter.
1. Above 66%: hammer arc and overhead slam (ring to jump or dodge out of).
2. 66-33%: also throws rolling gears and calls tin soldiers.
3. Below 33%: the safe floor shrinks to a lit circle, and he charges a crystal pulse. Spark, or any heavy
   hit, on the pack stops the pulse.
A Totoy timed block staggers him, as with the Aswang.

## Story and rewards
Main quests m7-m12 (one per level, auto-accepted after m6). Side quests in 2-3's market: acorn badge,
medicine delivery, carpenter's hammer, and the three runaway glowbugs in 2-2. New material: crystal shards.
Tao sells a World 2 shelf after the Aswang. One new folklore page per outdoor level.

## Left to the builder
Exact layouts, numbers and dialogue. Every level must pass the layout validator for all three heroes and
have a hint beside each puzzle, a checkpoint before the boss, and relief in the ground.
