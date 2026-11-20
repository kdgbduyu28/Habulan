# Habulan — design

Date: 2026-11-20 · Repo: github.com/kdgbduyu28/Habulan (public, empty)

## Intent

Habulan ("chase", the Filipino street game of tag) is a short-session mobile action RPG
set in Filipino folklore. You roam an open field, walk up to dungeon entrances, check
whether your heroes are ready for them, and go in when you are. Inside, combat is
Diablo / Minecraft Dungeons-flavoured: your hero auto-attacks and you tap skills.

It has two jobs, equally weighted:

1. **A game the owner wants to play** on their Android phone, in short sessions.
2. **A portfolio showcase**: playable in a browser from the owner's portfolio site
   (Astro, timothy-borja.pages.dev) without installing anything.

## Release plan

1. **First playable slice (tagged + deployed):** the overworld (with all 6 entrances placed;
   4 shown as "sealed"), all 3 heroes, **dungeons 1–2** (Punso ng Duwende, Kweba sa Sapa)
   with their bosses, the full loot/stash/shop system, saving, each hero's story up to the
   end of dungeon 2, APK + web build.
2. **v1:** dungeons 3–6, the remaining enemies/bosses, every hero's full storyline and
   ending, and the portfolio page.

## Goals (v1)

- **Portrait**, one fixed **isometric** camera (~45° down), on both the overworld and in
  dungeons.
- **Overworld**: an open field to walk around (Pokémon-route feel): paths, grass, trees, a
  small barrio hub, and dungeon entrances scattered around.
- **Inspect before you commit**: next to an entrance, an Inspect button opens a dungeon
  card. From the card you pick a hero and enter, or back off.
- **Dungeons**: a short chain of rooms ending in a boss. Clear a room to open the next one.
- **Combat**: virtual joystick to move; the hero **auto-attacks** the nearest enemy in
  range; **3 skill buttons + dodge** to tap, each on a cooldown.
- **Roster of 3 heroes in one save**: Barbarian, Mage, Archer. You choose who enters each
  dungeon. Each hero levels separately.
- **Persistent loot** (Diablo-style): gear with rarity and random affixes that you keep.
- **Filipino-myth setting**: aswang, tikbalang, manananggal, kapre, duwende, tiyanak.
- **Builds**: Android APK and a web build.

## Non-goals (v1)

- The survivors-style roguelite. It's a **separate game later**, possibly named
  *Langit Lupa*.
- Guns / a 4th class: later, but the class system must make adding one a data-only change
  plus new assets.
- Taking a party of heroes into one dungeon: later. The roster design keeps the door open.
- Multiplayer, accounts, cloud saves, ads, in-app purchases, store listings.
- iOS builds (Godot can do it later; not a v1 target).
- Filipino-language UI (English UI with Filipino names; i18n later, like Gawain/Pabili).

## Anti-goals (a failure even if it works)

- Anything that demands long-term commitment: energy timers, daily-login rewards, grind
  walls, FOMO events. A dungeon run should take **5–10 minutes**, and you should be able to
  stop at any time.
- Pay-to-win or monetisation hooks of any kind.
- A web demo that won't load or stutters on a mid-range phone; for a showcase that's worse
  than no demo.
- Looking like a copy of an existing game. Genre mechanics are fine; names, characters, art
  and maps are original (plus CC0 asset packs).

## Constraints

- **Engine**: Godot 4 (latest stable 4.x), GDScript, **Compatibility renderer** (OpenGL ES 3
  / WebGL 2) so the same project runs on phones and in browsers.
- **Web export**: single-threaded (no `SharedArrayBuffer`, so no COOP/COEP headers needed on
  Cloudflare Pages).
- **Performance targets**: up to ~20 enemies on screen.
  - **APK: 60 fps** on the reference device, the owner's **Redmi Turbo 3** (Snapdragon 8s
    Gen 3, so high-end). Because that phone is fast, also sanity-check on a weaker profile
    (lower quality settings) so the game isn't tuned only for a flagship.
  - **Web build: 30 fps or better on mid-range phone browsers**, using a lighter quality
    profile (no real-time shadows, fewer dynamic lights, lower resolution scale). Desktop
    browsers should hit 60. Download under ~40 MB.
  - **One early performance spike** on the real device, before content production: the
    overworld + one dungeon room with 20 animated enemies, on the APK and in the phone's
    browser. This is the one exception to "no builds mid-development", so ask the owner
    before running it.
- **Disk is tight** on the dev Mac (~22 GB free). Godot editor + export templates ≈ 1.5 GB;
  the Android SDK (with NDK) and JDK 17 are already installed.
- **Public repo**: every asset must be redistributable. KayKit, Kenney and Quaternius packs
  are CC0. Credit them in `CREDITS.md` anyway.
- **Release pipeline matches the owner's other apps**: APK built on GitHub Actions when a
  `v*` tag is pushed, attached to a GitHub Release; web build deployed to Cloudflare Pages.
- **Owner's working style**: while features are in progress, write code without running
  builds/tests/previews; verify when the owner asks.

## Approaches considered

| Decision | Options weighed | Picked | Why |
|---|---|---|---|
| Engine | Godot 4 · Unity · Expo/React Native + a canvas lib | **Godot 4** | Small install, free, no account, exports Android + web from one project. Unity is several GB and heavier than needed; Expo has no tilemap/animation/collision tooling. |
| Game shape | Survivors-style roguelite · overworld + dungeons ARPG | **Overworld + dungeons** | Owner wants to roam and pick dungeons; roguelite becomes a separate game. |
| Camera | Over-the-shoulder 3rd person (landscape) · high chase-cam (portrait) · fixed isometric (portrait) | **Fixed isometric, portrait** | Owner wants portrait; over-the-shoulder needs landscape to see anything to the sides. |
| Art | Low-poly 3D (KayKit) · 2D isometric sprites · 2D cutout chibi I draw | **Low-poly 3D, KayKit** | Ready-made animated Barbarian/Mage/Rogue; chunky cartoon look meets the "basic gfx like Battleheart" bar; 2D isometric needs 4–8 directions of art per animation. |
| Combat input | Manual aim + attack button · auto-attack + tap skills · turn-based | **Auto-attack + tap skills** | Owner's choice; plays one-handed in portrait. |
| Heroes in a save | One hero per save slot · roster in one save · one hero who swaps class | **Roster** | Owner's choice; leaves room for a party later. |
| Loot | Run-only (roguelite) · persistent | **Persistent** | Follows from overworld + "am I ready for this dungeon?" |

## How it plays

### Screen (portrait)

```
┌──────────────────────┐
│ ♥▓▓▓▓▓░  Lv 7  ⏸     │  HP, hero level, pause
│ Bantay ⚔ Barbarian   │  current hero / location
│                      │
│     🌳    👹         │
│        ⚔️🧍   👹      │  isometric 3D, camera follows hero
│   👹        🪨        │
│          💰          │
│                      │
│  ( ◉ )      [S1][S2] │  joystick bottom-left (floating)
│   move      [S3][⟳] │  3 skills + dodge bottom-right
└──────────────────────┘
```

On the overworld the skill cluster is replaced by context buttons (**Inspect** near an
entrance, **Talk** near the shop). On desktop browsers the game renders as a centred phone-shaped
column, with WASD/arrows to move, 1/2/3 for skills and Space to dodge.

### Overworld

- One hand-built map: a barrio hub (a sari-sari store and a save/rest spot) surrounded by
  fields, a river, a forest edge and hills. Walking from one end to the other takes about a
  minute.
- **6 dungeon entrances in v1**, spread out so harder ones sit further from the barrio.
  Proposed (names and themes are the builder's to refine):

  | # | Dungeon | Rec. level | Boss |
  |---|---|---|---|
  | 1 | Punso ng Duwende (anthill mound) | 1 | Duwende King |
  | 2 | Kweba sa Sapa (river cave) | 4 | Giant Tiyanak |
  | 3 | Balete Grove | 7 | Tikbalang |
  | 4 | Lumang Simbahan crypt | 10 | Manananggal |
  | 5 | Kapre's Tree | 13 | Kapre |
  | 6 | Pintuan ng Impyerno | 16 | Aswang Lord |

- Light ambient enemies roam the field near the harder dungeons. Fighting them gives a little
  XP but no meaningful loot, so grinding them isn't worthwhile.

### Inspect card

Shown when you tap Inspect at an entrance:

- Name, art banner, number of rooms, recommended level
- **Readiness for each roster hero**: green (at or above recommended), yellow (1–2 levels
  under), red (3+ under)
- Enemy types (silhouettes until met once, then named), boss (silhouette until beaten)
- Reward tier (best possible rarity) and gold range
- Your record: cleared yes/no, best clear time
- Buttons: hero picker, **Enter**, **Back**

Dungeons can be entered at any level; red just warns you.

### Dungeons

- Each dungeon is **3–5 hand-built rooms + a boss room**, in a fixed order (no procedural
  generation in v1). Enemy spawn sets per room are data, so they're easy to tune.
- A room locks when you enter and opens when it's cleared. Loot drops on the floor and you
  walk over it to pick it up (gold and potions auto-pick up; gear shows a rarity beam).
- Health potions: 3 slots per run, refilled at the barrio, used with a potion button next to
  the HP bar.
- **Retreat**: from the pause menu, any time. You keep XP and loot picked up so far.
- **Death**: you return to the dungeon entrance and keep XP, but **lose gear picked up
  during this run** (gold kept). *(Builder's call; easy to change later.)*
- **Clearing** the boss gives a guaranteed rare-or-better drop for the hero's class, and the
  first clear also gives a bonus chest.

### Heroes and combat

All three heroes start at level 1 and are available from the start. Each has a basic
auto-attack plus 3 skills (unlocked at levels 1, 3 and 6) and the shared dodge roll
(~0.4 s of invulnerability, 2 s cooldown). Skills aim at the nearest enemy
(drag-to-aim is a stretch goal).

| | Barbarian | Mage | Archer |
|---|---|---|---|
| Auto-attack | Bolo swing (melee arc) | Arcane bolt (ranged) | Arrow (ranged, longest reach) |
| Skill 1 (Lv 1) | **Trumpo Whirlwind**: spin, hits all around | **Kidlat**: chain lightning | **Volley**: fan of arrows |
| Skill 2 (Lv 3) | **Leap Slam**: jump to target, AoE stun | **Orasyon Shield**: absorb damage | **Bitag**: drop a snare trap |
| Skill 3 (Lv 6) | **Sigaw**: war cry, damage buff | **Apoy Nova**: fire ring | **Ulan ng Pana**: arrow rain on an area |
| Feel | Tanky, high HP | Fragile, big AoE | Kiting, single-target |

Numbers (damage, cooldowns, ranges) are the builder's to tune.

**Classes, skills, weapons, enemies, items and dungeons are data** (Godot `Resource` files),
so a Gunner class later means new resources and assets, not new systems.

### Story (one storyline per hero)

Each hero has **their own storyline**, so playing the second and third hero is a new
campaign, not a grind to catch up.

- **Same 6 dungeons, a different story through them.** Rooms and bosses are shared; what
  changes per hero is why they're there, the dialogue, the boss's lines, and **one personal
  side room** per hero in some dungeons. *(The owner's pick over hero-exclusive dungeons.)*
- Draft premises (Claude drafts, the owner edits):
  - **Barbarian**: a former *bantay* (village guard) hunting the aswang that took their village.
  - **Mage**: a *babaylan* apprentice chasing a stolen anting-anting.
  - **Archer**: a hunter tracking the tikbalang that "marked" them.
- The three stories meet at **Pintuan ng Impyerno**, and each hero gets their own ending.
- Told in **short skippable scenes**: 2–5 lines of dialogue with portraits, on arriving in the
  barrio, talking to NPCs, entering a dungeon for the first time, and after a boss. No long
  cutscenes. Story text lives in data files (one per hero), not in scene scripts.
- Each hero's story progress is saved separately; dungeon clears are per hero.

### Progression and loot

- Each hero has their own XP, **level cap 20**, and stat growth (HP, power, defence). The XP
  curve is tuned so **one hero playing their storyline through the 6 dungeons reaches about
  the recommended level of each next dungeon** without replaying. Levels 17–20 are slack for
  replays and future content.
- **Skill ranks**: every skill gains a rank every few levels (more damage, shorter cooldown, a
  small upgrade at max rank), so levels 7–20 still change how a hero plays.
- Replaying a cleared dungeon is allowed (for loot) but never required.
- **Gear slots**: Weapon (class-specific type), Armour, Anting-anting (amulet, any class).
- **Rarity**: Common (white), Rare (blue), Epic (purple), Legendary (orange).
  Common 0 affixes, Rare 1, Epic 2, Legendary 3 + one special effect
  (e.g. "Trumpo Whirlwind leaves a fire trail"). About 12 affixes in the pool (crit, attack
  speed, HP, move speed, cooldown reduction, lifesteal…), and about 6 legendary effects, 2 per class.
- Item power scales with the dungeon's level.
- **Shared stash** for the whole roster (60 slots); heroes equip from it. Items show which
  classes can use them.
- **Sari-sari store** in the barrio: sell gear for gold, buy potions and potion-slot
  upgrades. No gambling or random boxes.

### Enemies

| Enemy | Role |
|---|---|
| Duwende | Small, swarms in groups |
| Tiyanak | Ambusher: hides, then pounces |
| Aswang | Fast melee chaser |
| Tikbalang | Charges in a straight line |
| Manananggal | Flies, swoops in to dive-attack |
| Kapre | Slow tank, throws rocks |

Built by recolouring and kitbashing KayKit Skeletons/monster models and simple shapes.
They'll read as stylised, not detailed. Bosses are scaled-up variants with 2–3 attack
patterns and a visible wind-up before big hits.

### Saving

- One local save file (`user://save.json`, versioned for migrations). Autosaves on returning
  to the overworld, on stash/shop changes, and on pause/app background.
- Closing the app mid-dungeon counts as a retreat (you keep what you picked up), and you
  resume on the overworld at that entrance.

### Audio

CC0 SFX (Kenney packs) and one or two CC0 music loops (overworld vs dungeon). Mute
toggles in the pause menu.

## Art and assets

- **KayKit** (Kay Lousberg, CC0): Adventurers (Barbarian, Mage and Rogue → Archer with a bow),
  Skeletons (base for enemies), Dungeon Remastered (rooms), plus a nature/village pack for
  the overworld. The builder confirms which packs exist and their exact licences at download.
- Gaps get filled with Kenney/Quaternius CC0 models, or simple models built in Godot from
  primitives.
- Stylised lighting: warm torchlight in dungeons, a soft sun on the overworld.
- App icon and title art: simple and original (the Habulan wordmark + a hero silhouette).

## Builds and release

- **Android**: Godot Android export (Gradle build off; standard templates), built on GitHub
  Actions on `v*` tags and attached to a GitHub Release, the same pattern as Presyo/Gawain.
  Debug-keystore signing is fine for v1; release-key secrets optional, as in Presyo.
- **Web**: Godot web export (single-threaded), deployed to Cloudflare Pages
  (`habulan.pages.dev` or the nearest free name). Wired into `scripts/release.sh` like the
  other apps.
- **Portfolio**: a Habulan project page on timothy-borja.pages.dev with a **Play in browser**
  link and an APK link. This is a follow-up after v1 is playable.

## Testing

- Pure game logic (damage, loot rolls, affix generation, XP curve, save load/migrate) lives in
  plain scripts that don't depend on scenes, tested with **GUT** in headless Godot, run in CI.
- Gameplay feel is verified by playing the web build and the APK. Per the owner's working
  style, that happens when they ask, not after every feature.

## Left to the builder

- Exact numbers: stats, damage, cooldowns, XP curve, drop rates, prices.
- Room layouts, overworld layout, dungeon names/themes within the folklore setting.
- Code structure and scene layout, as long as content stays data-driven.
- Which specific CC0 models are used for each enemy.
- Folder layout, CI details, Cloudflare project name.

## Later (not v1)

- A harder "Gabi" (night) mode for cleared dungeons, with better loot, as the endgame.
- Gunner class (guns), then other classes.
- Taking 2–3 roster heroes into a dungeon together (Battleheart-style party).
- More dungeons/regions, procedural rooms, elite affixes on enemies.
- Filipino-language UI.
- iOS build.
- The separate survivors-style roguelite.
