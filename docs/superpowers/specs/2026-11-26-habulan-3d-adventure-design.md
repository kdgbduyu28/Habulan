# Habulan: 3D action-adventure rewrite

Date: 2026-11-26 · Repo: github.com/kdgbduyu28/Habulan (same repo, `main`)
Supersedes `2026-11-23-habulan-run-and-gun-design.md`, the 2D Metal Slug-style
run-and-gun. That game is dropped entirely. Its 24 commits were never pushed and never run.
They stay in git history only.

## Source material (owner's own)

- `docs/concept/HABULAN_RPG_Design_Bible.pdf` is the **new design bible**. It covers the
  vision, the three heroes, the camera and controls, combat, six worlds with routes, dungeons
  and bosses, the NPCs, the RPG economy, the HUD and the roadmap. **Where it disagrees with
  the older material, the bible wins** (owner, 2026-11-26).
- `docs/concept/heroes.webp` shows how the heroes **look**: faces, outfits and front/side/back
  turnarounds.
- `docs/concept/monsters.webp` shows how the Aswang, Duwende, Tikbalang and Kapre look. The
  Multo sheet is reused as the look reference for the White Lady.
- `docs/concept/HABULAN_Game_Concept_Design.pdf` is the older concept. It is used only where
  the bible is silent.

Where this doc and the bible disagree, this doc wins. It records the owner's later
decisions: levels picked from a lobby, one hero per level, web + Android.

## Intent

*Habulan: chase the halimaws back into the dark.* An original, Filipino-folklore
**third-person 3D action-adventure**. It uses the classic 3D-adventure conventions: lock-on
combat, block/dodge/counter, item-and-ability puzzles, hand-built dungeons and multi-phase
bosses. The structure is **Archero/Dicero-style**: from a campfire lobby you pick one hero, pick
a level on the world map, and play it through.

It has two equal jobs, unchanged from earlier designs:

1. **A game the owner wants to play** on their Android phone (Redmi Turbo 3).
2. **A portfolio showcase** playable in the browser from timothy-borja.pages.dev.

## Decisions made with the owner (2026-11-26)

1. **Full rewrite in 3D.** Nothing of the 2D gameplay is kept.
2. **Platforms: web + Android** on Godot's **Compatibility renderer**. Touch, keyboard and
   gamepad are all supported. The look is **stylized toon**, not high-end lighting.
3. **Heroes and bosses match the owner's designs.** They are custom 3D models built from
   `heroes.webp` / `monsters.webp`. Free CC0 packs are used **only** for environments, props and
   minor enemies.
4. **The new PDF wins on conflicts:**
   - Totoy carries an **arnis stick** and a **round metal trash-can lid**, not a tsinelas and pot lid.
   - **Boy Teks** uses **Teks cards/discs** only. There is no trumpo, and the name drops "& Trumpo".
   - World 5's boss is the **White Lady**.
   - Hearts / stamina / focus replace the old 100 HP / 3 lives / no-MP rules.
5. **One hero at a time, chosen in the lobby before a level, locked for that level.** There is
   no mid-level swapping and no party on screen.
6. **Any hero can finish every level (option A).** The main path always has a solution for
   each hero. Each level also hides **hero-only extras**, and the level card shows which ones
   are still missing.
7. **Levels are authored as data** (option 1). Text layout files are assembled into Godot
   scenes by a tool.

## Release plan

- **v0.2.0 (this doc): World 1, The Haunted Forest, as the bible's vertical slice.** It
  includes the lobby, the world map, all three heroes, World 1's levels including the Cursed
  Forest Shrine dungeon and the Aswang, the Ermitanyo's quests, Misteryosong Tao, XP,
  upgrades, saving and the HUD. It **replaces** the old game at habulan.pages.dev and the APK,
  and the portfolio page is updated to describe it.
- **Playtest World 1** against the bible's vertical-slice checklist (§15) before building more.
- **Later:** Worlds 2–6 reuse the same level kit, enemy and boss templates.

## Goals (v0.2.0)

### Display, camera and controls

- **Landscape**, 1280×720 base, with stretch `expand` so wide phones show more. Android
  orientation is locked to landscape.
- **Camera** (bible §3): a follow camera behind and slightly above the hero, with soft lag,
  collision avoidance (it never clips through walls) and automatic recentering when you stop
  steering. It moves closer in tight interiors. Sensitivity and invert are in settings.
- **Lock-on** (bible §3) targets the nearest visible enemy or puzzle object in front of the
  hero, shows a clear reticle and cycles between nearby targets. It breaks when the target
  dies, gets too far, or stays hidden for too long. On bosses it prefers the current weak
  point. Lock-on helps but is never required.
- **Keyboard / mouse** follows bible §3:
  - WASD to move, mouse for camera, E to interact, Space to jump, left mouse for light attack,
    right mouse for heavy attack.
  - Q blocks/guards, Left Shift dodges, Tab or the wheel locks on and cycles targets.
  - Hold F to aim/cast, 1–4 for quick items, Esc to pause.
- **Gamepad** uses the bible's controller column.
- **Touch:**
  - A virtual stick on the left moves the hero.
  - Dragging on empty screen space on the right turns the camera.
  - The right side has these buttons:
    - **Attack**: tap for light, hold for heavy.
    - **Dodge**.
    - **Guard/Aim**: Totoy blocks, Nene aims, Teks casts.
    - **Skill**: the hero's tool or spell.
    - **Lock-on**: tap to lock, tap again to cycle, swipe to release.
    - **Jump**.
    - **Interact**: contextual, appearing only near something usable.
  - On touch, lock-on **auto-acquires** when an enemy starts an attack nearby. This can be
    switched off.

### Movement set (bible §3, trimmed for v0.2.0)

Walk, run, jump, short ledge climb, ladders, push/pull marked blocks, crouch through marked
gaps and dodge-roll. **Not in v0.2.0:** swimming and wall climbing. Traversal rules are shown
visually (marked ledges, marked blocks, marked anchors) and stay consistent.

### Combat (bible §4)

Combat is real-time and every enemy attack is readable. Each attack has a wind-up animation, a
sound and a movement cue. Every audio cue also has a visual equivalent. Early enemies teach one
mechanic at a time.

- **Light attack:** fast and repeatable. **Heavy attack:** slower and staggers more.
- **Dodge:** every hero can dodge. It costs stamina and gives a short invulnerability window,
  tuned in playtests.
- **Block / timed counter:** only Totoy blocks. His lid cuts frontal damage, and a block timed
  to the hit opens a short counter window.
- **Stamina** pays for charged attacks, dodge chains and some traversal. It refills quickly
  when unused.
- **Focus** (Boy Teks only) pays for spells. It refills at checkpoints, from pickups and slowly
  over time.
- **Hearts belong to the player, not the hero:** World 1 starts with **3 hearts** whichever hero you pick, and heroes differ in damage taken (Totoy least, Nene most). Damage is in quarter hearts. Heart containers
  come from the boss and from heart pieces (4 pieces = 1 heart).
- **Enemy health** shows only while an enemy is locked on, or as a boss bar. Damage numbers are
  optional and off by default.

### The three heroes (bible §2, looks from `heroes.webp`)

| Hero | Look (from the sheet) | Melee | Guard / Aim button | Skill button | Strengths |
|---|---|---|---|---|---|
| **Totoy Patintero**, front-line defender | spiky black hair, red headband, red scarf-cape, white tee, rope belt, brown shorts, red sneakers | **Arnis stick**: quick single-stick strikes, two-handed overhead heavy, low sweep | **Trash-can lid** block, timed counter, shield bash | **Lid throw**: a boomerang that hits switches and enemies at medium range and returns | takes the least damage per hit, stagger, breaks weak barriers, moves heavy blocks |
| **Nene Tirador**, precision fighter | black ponytail with a red tie, yellow floral tee, denim shorts, red pouch, red sneakers | quick **slingshot-frame jab** plus a kick, made to buy space | **Aim** the slingshot over the shoulder (auto-aims slightly when locked on) | **Ammo cycle**: pebble (basic), seed (plant/switch interaction), resin (sticky slow), spark (briefly lights or ignites a target) | best range, weak points, distant switches, cutting ropes |
| **Boy Teks**, magic and support | black "TEKS" cap (red brim), purple rune cape, black tee with a gold emblem, brown shorts | **Card slash**: short-range thrown cards | **Cast**: aim the selected spell | **Spell cycle**: **reveal** (hidden objects, enemy states), **spark** (damage, lights and activates mechanisms), **gust** (pushes enemies and light objects), **ward** (short shield bubble) | finds secrets, controls space, works magical mechanisms |

- **All three abilities and all ammo/spells exist from the start.** Levels and upgrades
  strengthen them rather than gating them. The exception is the bible's later bow upgrade for
  Nene, which comes from Tao.
- **They must feel distinct within 30 seconds.** Totoy stands and trades blows, Nene keeps her
  distance, and Teks controls the field.
- The bible's §2 team-synergy examples are reworked for one hero per level (see the puzzle
  rule below).

### Puzzle rule (decision 6)

- **The main path never needs a specific hero.** Every main-path puzzle verb has a solution
  for each hero:

  | Verb | Totoy | Nene | Boy Teks |
  |---|---|---|---|
  | Hit a switch | lid throw | slingshot | spark |
  | Weigh down a plate | stand on it / push a heavy block onto it | push a light block or pot onto it | gust a light object onto it |
  | Clear a barrier | break it | spark pellet ignites it (if wooden) | spark or gust |
  | Find the way on | follow lantern trails (all) | follow lantern trails (all) | reveal |
  | Light a brazier | — (carry a lit torch, all heroes) | spark pellet | spark |

  Where a verb has no natural fit for a hero, the level gives a shared fallback. For example,
  any hero can carry a torch.
- **Two-step puzzles replace the bible's two-heroes-at-once puzzles.** A block Totoy shoves
  onto a plate **stays** there. A switch Nene shoots stays open for a few seconds, so you run.
  A Teks reveal lasts long enough to walk the revealed path.
- **Hero-only extras: every level has at least one per hero.** Examples:
  - **Totoy:** a cracked wall only his heavy breaks, or a stuck mechanism he braces.
  - **Nene:** a far switch, a high rope, or a moving target only her shot reaches.
  - **Teks:** an invisible path or a hidden chest only reveal shows.

  Extras give heart pieces, materials, gold, folklore pages or cosmetics, **never** main-path
  progress. Each level card in the world map shows a slot per hero extra, filled once that
  extra is found.

### World 1: The Haunted Forest (bible §6, World 1)

The bible's route (Starting Camp → Old Footpath → Broken Bridge → Lantern Clearing → Abandoned
Hamlet → Cursed Shrine) is cut into **6 levels** (four outdoor levels, the dungeon and the boss). Each runs 8–15 minutes and has checkpoints (the boss level is shorter):

| Level | Covers (bible route) | Teaches / contains | Ends with |
|---|---|---|---|
| **1-1 Old Footpath** | Starting Camp → Old Footpath | movement, interact, camera, lock-on, block/dodge, first enemies (forest imps), first checkpoint | a small fight in a clearing |
| **1-2 Broken Bridge** | Broken Bridge → riverbank path (optional) | ranged targeting, push blocks, the first two-step puzzle, shadow bats; optional riverbank branch to the **hunter's cache** | the bridge is repaired |
| **1-3 Lantern Clearing** | Lantern Clearing | restore **three spirit lanterns** (main quest), root-bound husks, lantern wisp, the first **elite** (a big root-bound husk) | all three lanterns lit, and the shrine key's location is revealed |
| **1-4 Abandoned Hamlet** | Abandoned Hamlet | NPC side quests (lost charm, hunter's trap, family keepsake), find the **shrine key**, **clear a spirit nest** (a mini-boss arena) | the shrine key |
| **1-D Cursed Forest Shrine** | Cursed Shrine dungeon | bible room flow, reworked for one hero: **Entry Hall** (lock-on test), **Lantern Room** (flame marks: Teks reveals them, others follow lantern smoke), **Split Walkway** (switch: any hero), **Root Gate** (counterweight: Totoy braces it; others use a block plus a plate), **Spirit Gallery** (a two-step puzzle using all verbs), then a checkpoint | the boss door |
| **1-B Aswang** | boss chamber | **ASWANG**, see below | the **Spirit Lantern** reward, a heart container, and the world cleared |

- **Unlocking:** each level unlocks the next, and 1-B unlocks after 1-D.
- **Replays:** levels can be replayed freely to collect missing extras.
- **Spirit Lantern (world reward, every hero):** reveals hidden spirit trails and invisible
  marks. Once owned, it opens **new optional routes in earlier World 1 levels**, so replays are
  worth it. It is a quick item usable by all three heroes, so it does not replace Teks's reveal
  spell, which reveals more.
- **Secrets** (bible): the hunter's cache (1-2), a shrine behind a waterfall, a folklore page,
  and a shortcut that reopens the shrine path from the hamlet (it skips 1-4's walk on replays).

**World 1 enemies** (bible): **forest imps** (rushing scouts), **shadow bats** (fliers in small
groups), **root-bound husks** (slow brutes with a big telegraphed swing), and the **lantern
wisp** (a ranged spirit that hides in darkness). There is one **elite** (the big husk) and one
**mini-boss** (the spirit nest). Minor enemy models may come from CC0 packs, recoloured to
match.

**Boss: ASWANG** (bible §6; look from the Aswang sheet: long wild hair, bat wings, torn
clothes, claws, red eyes):

- **Phase 1:** stalks the arena edge and dives after a screech (the screech is the tell).
- **Phase 2:** puts out the arena lanterns and makes **shadow doubles**. The real body has a
  readable tell that **every hero** can find:
  - **Teks:** reveal shows it outright.
  - **Nene:** a spark pellet lights the real one.
  - **Totoy:** watch the shadow on the floor; only the real body casts one, and he counters its
    dive.
- **Phase 3:** faster, but the same tells.
- The arena has a **checkpoint right outside**, and the fight has fair recovery windows.

### Lobby (campfire, Archero/Dicero-style)

The home screen is a **3D campfire clearing at night**, with the three hero models sitting
around the fire. This reuses the 2D build's campfire idea and layout.

- **Selecting a hero:** tap a hero to select them. They stand up, and a "P1" marker and glow
  appear.
- **Hero cards:** each card shows the hero's colour (Totoy red, Nene gold, Teks purple),
  portrait, name, role, a short line, and their **upgrade summary**.
- **Right-side menu:**
  - **Journal**: Ermitanyo's quests, plus the folklore pages and bestiary.
  - **Upgrades**: Misteryosong Tao.
  - **Equipment**: per hero, plus charms.
  - **Settings**.
  - **Exit**, hidden on web.
- **Notifications:** a red dot appears when something can be claimed.
- **Top bar:** gold, materials and the **shared player level/XP** bar.
- **START ADVENTURE** opens the **world map**:
  - The map shows six world panels with their bible names. World 1 is open; Worlds 2–6 show
    their name, art and boss, and are locked as "coming soon".
  - World 1 shows its 6 level cards. Each card has a name, a done mark, and a slot per hero
    extra (filled, or empty with the hero's icon).
  - Tapping a level opens a panel with its name, its recommended level against yours, the
    selected hero (changeable right there) and **PLAY**.

### NPCs (bible §12)

- **Ermitanyo**, an old hermit, is the quest giver. He appears at the campfire (it's his fire)
  and inside some levels. He gives the short story beats: a short intro before 1-1, a line
  before the shrine, and the ending after 1-B. He hands out main quests, regional quests and
  hero trials (e.g. "clear 1-2 as Nene without taking damage"). Each quest shows its objective,
  current step, reward and state (bible §12 flow: accept → journal → markers → complete →
  return → reward).
- **Misteryosong Tao**, a hooded merchant, sells at the campfire and has one stall in 1-4. He
  sells **fixed upgrades, not random loot** (bible §12–13):
  - **Totoy:** reinforced arnis grip, balanced hardwood stick, riveted lid rim.
  - **Nene:** stronger band, improved pouch, trick pellets; the bow comes later.
  - **Teks:** Teks focus, an expanded charm pouch, spell efficiency, a longer ward.
  - **Shared:** health/defense charms, an extra quick slot.
  - **Consumables:** healing food, a stamina snack, lantern oil, a temporary ward.

  Stock grows after each world boss. **Story progress never needs a purchase.**
- **Villagers / hamlet NPCs** give World 1's side quests.

### RPG layer (bible §13)

- **One shared player level** across all three heroes, so swapping never feels like starting
  over. The cap is 24 over the full campaign, and World 1 covers levels 1–4.
- **XP sources:** XP comes mainly from quests, bosses, discoveries and hero extras. Ordinary
  enemies give a little. **No grinding is needed:** clearing each World 1 level once, buying
  nothing, is enough to beat the Aswang.
- **What a level-up gives:** a small amount of max stamina, focus and damage. Real power comes
  from tools, upgrades and skill, **not stat inflation**.
- **Gold** comes from quests, chests and challenges, and is spent at Tao.
- **Materials:** World 1 has wood, metal scraps and spirit dust. Crystal shards, sacred sap and
  echo fragments come in later worlds. Upgrades cost gold plus materials.
- **Equipment** is the per-hero upgrade line (above) plus **charm slots**: 1 at the start, more
  later. There are **no rarity tiers and no random affixes** (bible: "avoid confusing random
  loot tiers").

### Dying and checkpoints

- **There are no lives.** At 0 hearts the hero respawns at the **last checkpoint** with full
  hearts. Anything picked up since then is kept, except consumables already used.
- **Pause** offers resume, restart from checkpoint, restart level, and quit to lobby.
  **Quitting keeps** gold, materials, quest steps, extras and secrets found so far. The level
  itself just isn't marked cleared.

### Saving (bible §13)

- **Autosave** at every checkpoint, at level end, and on lobby changes. The save is local and
  versioned.
- **Resume:** if the app is killed mid-level, the next launch offers to **resume at the last
  checkpoint**.
- **No 2D save** was ever shipped. The live v0.1.0 ARPG save is **discarded** on first launch,
  using a new save key.
- Per-level playtest stats are kept: attempts, clears, time, deaths, hero used and extras
  found. A hidden stats screen (tap the version line 5× in Settings) shows them, as in the 2D
  design.

### HUD and menus (bible §14)

- **Exploration HUD:** hearts, a stamina ring (focus too for Teks), the equipped skill/ammo or
  spell, the quick item slot, a small compass that points to the current objective, a
  contextual interact prompt, and a short objective line. Keep clutter low.
- **Combat HUD:** the lock-on reticle, the locked enemy's health, a boss bar, and cooldown and
  focus feedback.
- **Accessibility (v0.2.0):**
  - Camera sensitivity and invert, reduced camera shake, and a vibration toggle.
  - Damage numbers on/off and subtitle size.
  - Touch lock-on auto-acquire on/off and aim assist.
  - Combat difficulty (Story / Normal), plus visual cues for every audio cue.
  - Remappable controls for keyboard and gamepad.
  - **Later:** a puzzle hint tier and colour/contrast options.

### Look and art pipeline

- **Style:** chibi proportions (big heads, short limbs, as on the sheets), **cel shading**
  (a stepped toon light) and **dark outlines** (an inverted-hull pass), so the 3D reads like
  the owner's drawings.
- **Lighting:** World 1 is moonlit. It uses one directional "moon" light with shadows, depth
  fog, emissive lanterns and spirit effects, and an unshaded night sky.
- **Characters (amended 2026-11-28, owner's pick: no Blender).** Heroes, the Ermitanyo, Tao
  and the hamlet villagers use the **CC0 KayKit Adventurers** rigged chibi characters
  (`assets/models/kaykit/adventurers/`, glTF, 76 shared animations, hand/head/chest slots).
  Each is recoloured to the owner's sheets with the toon shader, with parts it doesn't need
  hidden. The signature props (Totoy's arnis stick and trash-can lid, Nene's slingshot and
  pouch, Teks's TEKS cap, cape and cards) are **built in code** and attached to the slots.
  They are close look-alikes of the sheets, not exact copies.
- **Enemies and the Aswang: built in code** (toon primitives with procedural animation: idle,
  wind-up tell, hit squash, death), since the CC0 packs have no Philippine folklore creatures.
- **Environment: CC0 KayKit Halloween Bits and Dungeon Remastered** (glTF), re-materialed with
  the toon shader and night palette, plus code-built bushes, rocks, water and huts. Collision
  stays on the existing grid shapes; models are visual only.
- Blender stays an option for later exact likenesses. Nothing here depends on it.
- **Modular kit:** the level kit is a fixed set of pieces on a grid: floor, wall, wall-corner,
  doorway, stairs, ramp, ledge, ladder, bridge, plate, switch, brazier, block (light/heavy),
  cracked wall, gate, chest, checkpoint shrine, lantern, tree clusters, huts, rocks and water
  plane. Each piece is one scene with its collision built in.

### Level authoring (decision 7)

- **Level files:** each level is a **text layout file** in `data/levels/` holding:
  - **Grid layers** (floor height and modular pieces by cell) for built areas.
  - A **heightmap** (a small greyscale image in the repo) plus scatter rules for outdoor
    ground.
  - **Markers:** player start, checkpoints, enemy spawns and encounter triggers, puzzle objects
    and the links between them (switch → gate), NPCs, chests, hero-only extras (tagged with
    their hero), secrets, camera volumes, and level exit.
- **Builder tool:** a GDScript tool assembles a layout into a Godot scene: pieces, collision,
  navmesh, spawns and triggers. The game can also build at load time, so no generated scenes
  need to be committed (builder's call).
- **Validation:** a validator checks every layout, and runs in tests:
  - Every main-path puzzle is solvable by each hero, using the verb table.
  - Every level has at least one extra per hero.
  - Every link points to a real object.
  - The exit is reachable.

## Non-goals (v0.2.0)

- Worlds 2–6, their enemies and their bosses.
- Swapping heroes during a level, a party on screen, companions, co-op.
- An open, connected overworld. Levels are reached from the world map.
- Swimming and wall climbing.
- Voice acting, and cutscenes beyond short dialogue boxes with portraits.
- Filipino-language UI. The UI is in English with Filipino names, as before.
- iOS, accounts, cloud saves, leaderboards.
- Post-game challenge routes.

## Anti-goals (a failure even if it works)

- **A copy of an existing game.** Habulan uses the genre's conventions only: no names, art,
  music, UI or level layouts from Zelda, Archero, Dicero or anyone else. The bible says the
  same.
- **Mobile-game monetization:** no energy, ads, in-app purchases, daily-login rewards, gacha
  or FOMO timers.
- **A hero who can't finish a level**, or a level that needs grinding.
- **Heroes that feel the same with a different model.**
- **Heroes or bosses that don't look like the owner's designs.**
- **Unfair combat:** attacks without a readable tell, a camera that fights the player, or
  lock-on that grabs the wrong target.
- **A web build that won't load or stutters** on a mid-range phone.

## Constraints

- **Engine:** Godot 4.7.2, GDScript, **Compatibility renderer** (WebGL 2), single-threaded web
  export.
- **Performance:** 30 fps or better in mid-range phone browsers, 60 fps on desktop, 60 fps for
  the APK on the Redmi Turbo 3.
  - Budget draw calls with a modular kit, MultiMesh for scatter, and LOD/visibility ranges.
  - Use one shadowed light.
- **Size:** web download under ~60 MB.
  - **Cloudflare Pages caps each file at 25 MiB.** `release.sh` already gzips the wasm with a
    fetch shim. The `.pck` must also stay under the cap (compress textures; split the pck if
    needed).
- **Deploy:** the existing pipeline. `scripts/release.sh` deploys to Cloudflare Pages
  (habulan.pages.dev), and a `v*` tag triggers the GitHub Actions APK release. The export
  preset version goes from 0.1.0 to **0.2.0**.
- **Storage:** this Mac has ~25 GB free. The repo stays on the internal disk. The bulky tools
  and files go on an **external SSD** the owner will connect later: Blender, downloaded CC0
  packs, `.blend` sources, the Android SDK/Gradle caches, Godot export templates and build
  output.
  - If it's a new SSD, format it APFS (after the owner confirms), and everything above can live
    there.
  - If it's the existing exFAT SSD (which holds Groundwork data; never reformat it), only plain
    files go there, and the apps/toolchains stay internal.
  - Until the SSD is connected, steps that need it wait, and work that doesn't (code, data,
    tests, layouts) goes first.
- **Tests:** GUT unit tests for rules, the economy, saves and the layout validator.
  `tools/smoke.sh` loads every level headless.
- **Project rule:** follow the owner's "build only when asked" rule for personal projects
  where it applies. Verification runs at the end, when asked.

## Approaches considered

**Hero structure:**
- (a) All three heroes on screen, switching freely, with companions.
- (b) One on screen, swappable mid-level.
- (c) **One hero picked per level in the lobby** *(owner's pick)*.

For hero-specific puzzles under (c):
- **A. Any hero can finish every level; hero-only extras** *(owner's pick)*.
- B. Some levels are tied to one hero (forces unwanted heroes).
- C. Every puzzle is identical for all heroes (heroes become cosmetic).

**Platform:**
- **Web + Android on the Compatibility renderer, toon look** *(owner's pick)*.
- Desktop-first on Forward+, which looks better but loses the web link and touch.
- Mobile renderer on Android + desktop, with no web.

**Art:**
- **Custom models for heroes and bosses from the owner's sheets, CC0 packs for the world**
  *(owner: "stick to our designs")*.
- All-pack characters (fast, but they don't look like the owner's heroes).
- Primitive toy figures (stiff).
- AI image-to-3D (needs a paid account, uneven rigs). This is still a possible later upgrade
  for heroes and bosses.

**Level authoring:**
- **Data layouts assembled by a tool** *(owner's pick)*: precise and testable, though dungeons
  look a bit grid-built.
- Hand-written scenes (error-prone without the editor).
- Blender-sculpted levels (slow to iterate).

## What carries over from the 2D code

| Keep (adapt) | Drop |
|---|---|
| `SaveGame` (new key/version), `Progress`, `Quests`, `XpCurve`, `Cooldown`, `Db`, `Shop`/`Tao` (fixed stock instead of rolled), `StatBlock`/`HeroStats` (simplified) | All stage, spawner, camera-math, touch-router, hero/enemy/projectile, sprite-cutter and rig code; `data/stages/`, `rigs.json`, `affixes.json`; `LootRoller` and rarity tiers |
| `ui_kit.gd`, dialogue box, pause and result panels, lobby panels (journal, Tao, settings, world map, all adapted), audio, the Lilita One font | The 2D World 1 data: stage names, the Aswang Queen, the Matriarch |
| `scripts/release.sh`, `.github/workflows` (`ci.yml`, `release.yml`), `tools/install_godot.sh`, `tools/smoke.sh`, export presets, GUT | |

## Left to the builder

- **Layout file format** (JSON vs. a custom text grid), grid cell size, and whether scenes are
  generated at build time or at load.
- **Assets:** which CC0 environment and animation packs to use, and which humanoid skeleton.
- **Shading:** the toon shader and outline details.
- **Modeling details:** for the custom models, polygon budget, how each part is built, and how
  the Aswang's wings are rigged.
- **Tuning numbers:** damage, stamina costs, focus costs, cooldowns, i-frames, enemy health,
  XP curve, prices, material drops, the recommended level per level.
- **The exact World 1 layouts** within the table above, plus the quest list, dialogue,
  bestiary and folklore-page text.
- **Attack patterns** for the elite, the spirit-nest mini-boss and the Aswang, within the
  phases above.
- **Placeholder looks** for villagers, pickups and checkpoint shrines. The Ermitanyo and Tao have no owner sheet, so they're modeled from the bible's descriptions (an old hermit, a hooded merchant) in the heroes' style.

## Calls I made (owner to check)

1. **World 1 as 6 levels:** 1-1 Old Footpath, 1-2 Broken Bridge, 1-3 Lantern Clearing,
   1-4 Abandoned Hamlet, 1-D Cursed Forest Shrine and 1-B Aswang. They use the bible's names,
   replacing the old map's Forest Trail / Spooky Grove / Witch's Hut / Shadow Woods.
2. **Level length is 8–15 minutes** with checkpoints, and checkpoint resume after the app is
   killed. This is longer than the 2D design's 3–5 minutes, because adventure levels need room.
3. **There are no lives.** You respawn at the checkpoint, and quitting keeps what you found.
4. **Every hero gets a dodge; only Totoy blocks.** Totoy's Skill is a **lid throw**, so he can
   hit switches too.
5. **Nene's ammo and Teks's spells are all available from the start.** Only the bow comes later.
6. **The Spirit Lantern is a quick item every hero can use** and opens optional routes on
   replays.
7. **One shared player level.** Upgrades are fixed per hero, with no rarity tiers or affixes.
8. **The lobby is a 3D campfire scene with the hero models.** The Ermitanyo and Tao live
   there.
9. **v0.2.0 ships World 1 and replaces the live site and APK,** as the 2D plan intended.
