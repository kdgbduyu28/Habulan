# Habulan Worlds 3-6 (design)

Approved in chat 2026-12-24: "Build all of it", then "not just world 3, but all worlds", "once you are done in all
levels, reassess what needs more improvement, the entirety of the game, then do it all, then release".
Source: docs/concept/HABULAN_RPG_Design_Bible.pdf pages 5-11. This file wins where they differ.

## Intent
Finish the campaign. Each world must feel like a different place with its own movement idea, not a reskin.

## Rules for every world
- Six levels: X-1..X-4, dungeon X-D, boss X-B. A world opens when the previous world's boss is cleared.
- Any hero finishes every level; one extra per hero in each; a hint beside each switch, barrier and lever;
  4+ checkpoints, one right before the boss; secrets; 8-12 min (boss 3-5).
- The main path never needs a gap jump, a world reward, or luck. Falling costs a heart quarter-set and
  returns the hero to safe ground (existing rule).
- Boss phases each add one behaviour. Every tell is seen as well as heard. Each hero has a special answer
  (Totoy timed block, Nene shot, Teks reveal), and any hero can win without it.
- Code-built art, sounds from our own scripts or CC0 already in the repo. No downloads. No Zelda look or names.
- Scares are atmospheric, never graphic. Folklore is treated with respect.
- Side quests have a payoff (item, charm, lore or a changed scene). One folklore page per outdoor level.
- Playable on the low graphics profile in a browser: about World 2's draw cost.

## World 3: Tikbalang Mountains (levels 9-12) - wind
Open sky at dawn, cliffs, waterfalls, rope bridges, fog.
- 3-1 Mountain Foot, 3-2 Split Waterfall, 3-3 Rope Bridge Camp (hub), 3-4 Wind Shrine (cliff lift),
  3-D Summit Temple (gust hall, turning bridge, bell chamber, weight room, fog mirror), 3-B Tikbalang.
- New: `wind` (steady push or timed gusts; also moves jumps), updrafts (a `bounce` with `look: updraft`),
  `swing_bridge` (turns into place), `bell` switches, `fog_bank`, `crumble` slabs, cliff lift.
- Enemies: ridge harrier (diver), stone sentry (a statue until you come near), wind wisp (its shot shoves),
  horned charger (rushes twice).
- Boss: P1 silhouettes charge down lanes, only the real one has a shadow and hoof dust; P2 wind reverses and
  arena edges break off; P3 double charge. Nene's hit interrupts the tell, Totoy's timed block counters the kick,
  Teks's reveal dispels the false ones. A charge that ends at a standing stone stuns him: works for everyone.
- Reward: **Wind Hook**: `hook` anchors in Worlds 1-3 pull the hero across optional gaps.
- Side: lost courier, the compass, three mountain bells, strange hoofprints.

## World 4: Kapre's Territory (13-16) - roots and fire
Night forest of giant trees, firefly groves, charred ground; an ancient guardian gone wrong.
- 4-1 Ancient Tree Gate, 4-2 Firefly Hollow, 4-3 Charred Clearing, 4-4 Root Maze (Watchtree landmark),
  4-D Rootbound Sanctuary, 4-B Kapre.
- New: burning ground with a clear tell (`fire_vent`, can be put out), growing root bridges (`root_bridge`,
  linked sources), smoke (`smoke`: hides, Teks's reveal or a gust clears it), thorn walls that burn or break,
  firefly lamps that light a path.
- Enemies: bark mask (throws itself, splits its mask), thorn crawler (leaves thorns), ember sprite (fire orb,
  put out by hits), root guardian (elite; only its glowing knots take full damage).
- Mini-boss in 4-D: Guardian's Rest (a great root guardian). Boss Kapre: P1 stomp shockwaves; P2 smoke with a safe
  channel, root knots, falling branch Totoy blocks; P3 sweeping branch. Beaten, he is freed, not killed.
- Reward: **Root Sigil**: `sigil_root` bridges/lifts in earlier worlds; +1 charm slot. Material: sacred sap.
- Side: guide woodcutters, firefly shrine, carved token, put out root vents.

## World 5: The Forgotten Village (17-20) - water and echoes
A drowned barrio at blue hour: tiled houses, chapel, graveyard, ghost lake.
- 5-1 Flooded Main Street, 5-2 Bell Tower Square, 5-3 Old Homes, 5-4 Ghost Lake Pier (graveyard path),
  5-D Sunken Shrine, 5-B White Lady.
- New: `sluice` + `flood` (water that drains to uncover floor), `echo_bell` posts (ring in the shown order; the order is
  seen as well as heard), `mirror` pairs, ferries (`ferry`, a ride along water).
- Enemies: mist shade (fades), drowned husk, bell wraith (ringing slows, visible ring), mirror double (repeats the hero's
  last attack).
- Mini-boss: Chapel Crypt keeper. Boss White Lady: P1 a visible wave over the lake; P2 mirror doubles, bell anchors, a
  sweeping arm; P3 platforms sink but a route always stays. She is laid to rest.
- Reward: **Echo Bell**: opens `echo_door`s in earlier worlds; the lantern button also stuns nearby spirits.
  Material: echo fragments. Side: letter, lantern, ferry repair, a spirit's name (changes the ending scene).

## World 6: Realm of Darkness (21-24) - everything at once
Ash plains, lava channels, broken monuments, the shadow citadel.
- 6-1 Ashen Border, 6-2 Broken Causeway, 6-3 Six-Seal Courtyard, 6-4 Corrupted Barracks, 6-D Shadow Citadel,
  6-B Hari ng Kadiliman, then the ending.
- New: `lava` (animated, a fall-out), `seal` (six; each broken by finishing its small trial), `corruption` (ground that
  hurts until its heart is broken), remixes of wind, roots, water and duwende gears.
- Enemies: corrupted versions (faster tells) of earlier kinds, void archer, shadow guard (shield up in front), seal warden (elite).
- Boss: P1 shadow blades and guards; P2 the floor corrupts, three seal points (any hero can do each; the named hero is
  faster); P3 a duel with fast attacks and clear rests.
- Reward: **Dawn Seal**: ending scenes and credits; "Dawn trials": replay any cleared level with tougher foes for gold.

## Approaches considered
One branch, one builder in sequence (slow); every world edits shared files in parallel (conflicts); **world packs**
(picked): each world's code and data in its own files behind one small interface, World 3 as the reference, 4-6 built in
parallel worktrees.

## After the worlds
Review the entire game (all worlds, camp, menus, combat, sound, tutorial, performance, docs), list what needs improving,
fix it, then release: main, tag, APK, habulan.pages.dev, portfolio page.
