# Habulan — 2D run-and-gun redesign

Date: 2026-11-23 · Repo: github.com/kdgbduyu28/Habulan (same repo)
Supersedes `2026-11-20-habulan-design.md` (the portrait isometric dungeon ARPG). That game is
dropped entirely; it stays recoverable from git history and the `v0.1.0` tag.

Source material (owner's own):
- `docs/concept/HABULAN_Game_Concept_Design.pdf` — worlds, stage structure, rules, NPCs, roadmap.
- `docs/concept/heroes.webp` — the three heroes, their faces, side-view turnarounds, ability icons.
- `docs/concept/monsters.webp` — Aswang, Duwende, Tikbalang, Kapre, Multo with turnarounds.
- Owner's mock-ups (shared in chat 2026-11-23; image files to be added to `docs/concept/` as
  `lobby.*`, `worlds.*`, `icon.*`): the campfire **character-selection lobby**, the **world map**
  (6 worlds × 4 named stages + a boss card each), and the **app icon** (a flaming "H" with the three
  hero silhouettes under a full moon).

Where this doc and the PDF disagree, this doc wins (it records later decisions: run-and-gun,
3 heroes, Habby-style lobby).

## Intent

*Habulan — chase the halimaws back into the dark.* A Filipino-folklore **side-scrolling
run-and-gun** (Metal Slug-style stages) with a **Habby-style lobby** (Archero / Dicero-style:
a home screen with tabs, hero and gear management, and a chapter/stage select with stars).
Three kid heroes, armed with Filipino street-game toys, shoot their way through haunted stages
and beat a boss at the end of each world.

Two equal jobs, unchanged from the first design:

1. **A game the owner wants to play** on their Android phone (Redmi Turbo 3), in short sessions.
2. **A portfolio showcase** playable in the browser from timothy-borja.pages.dev.

**Gameplay first.** The owner's priority for this release is shaping how it plays. World art
(backgrounds, tiles, boss, NPC art) comes in v2 from the owner; v1 uses placeholders for
everything except the heroes and enemies, which come from the owner's sheets.

## Release plan

- **v1 (this doc): World 1, The Haunted Forest, fully playable.** Lobby, world map, all 3
  heroes, 4 stages plus the boss stage (the Aswang Queen), lives/checkpoints, coins/XP/crystals,
  equipment, Misteryosong Tao's shop, Ermitanyo's quests, saving. Placeholder environments.
  **Replaces** the old game at habulan.pages.dev and as the next APK release; the portfolio
  page is updated to describe the new game.
- **Playtest World 1** (PDF §10) before committing to more stages: average stage time, deaths
  per stage, whether upgrades matter, whether each hero feels distinct.
- **v2:** the owner's world art; Worlds 2–6 (Duwende Village, Tikbalang Mountains, Kapre's
  Territory, The Forgotten Village, Realm of Darkness) with their enemies and bosses.

## Goals (v1)

### Display and controls
- **Landscape**, 1280×720 base, `canvas_items` stretch with `expand` so wide phones show more
  sideways. Orientation locked to landscape on Android.
- **Touch:** a virtual stick on the left (move; push up to aim up; push down to crouch, or to
  aim down while airborne). On the right: **Shoot** (hold for continuous fire), **Jump**,
  **Skill** (cooldown ability), **Special** (limited-count screen-clearer, shows a count).
- **Keyboard** (web/desktop): arrows/WASD move and aim, J shoot, K jump, L skill, I special,
  Esc pause. **Gamepad** mapped the same.

### Stages (the run-and-gun part)
- The player runs right through a linear stage. The camera follows and **never scrolls back**
  (the left edge is a wall).
- Stages are a chain of **segments**: open run-and-shoot stretches, then **lock arenas** where
  the camera stops until the wave is cleared and a "GO →" prompt appears.
- Enemies enter from both edges, drop from trees and rise from the ground. Up to ~20 on
  screen.
- Aiming: forward, up, and down while airborne (no free 360° aim).
- **Rescues:** tied-up villagers placed through the stage. Freeing one (touch or shoot the
  ropes) drops a pickup and counts toward that stage's star.
- **Pickups:** coins; food (heals); special refill (+1); **weapon power-ups** that upgrade the
  hero's primary shot for a limited number of shots (rapid, spread, heavy); a crystal in
  hidden spots.
- **Checkpoints** before hard sections (a lit lantern/marker you pass).
- **Pause:** resume, restart stage, quit to lobby. Quitting (or the app being killed
  mid-stage) forfeits that run's rewards, coins included; nothing else is lost.
- All three abilities (Shoot, Skill, Special) are available from level 1; levels only add
  ranks. **Power** (shown on the hero and as each stage's recommended power) is one number
  from hero level + gear stats.
- **Target length: 3–5 minutes per stage** (owner's choice: short phone sessions; replay
  value comes from stars and quests, not long stages).

### World structure (owner's world map: 4 stages + a boss stage per world)
Every world has **5 nodes**: four stages and a separate **boss stage** (owner's choice). Stage
names come from the owner's map; World 1 is built in v1, the rest are shown locked:

| World | 1 | 2 | 3 | 4 | Boss |
|---|---|---|---|---|---|
| 1 The Haunted Forest | Forest Trail | Spooky Grove | Witch's Hut | Shadow Woods | Aswang (Queen) |
| 2 Duwende Village | Duwende Hills | Hidden Tunnels | Duwende Market | Underground City | Duwende King |
| 3 Tikbalang Mountains | Mountain Path | Cliff Jump | Sky Bridge | Sacred Peak | Tikbalang |
| 4 Kapre's Territory | Enchanted Trees | Smoke Forest | Fireflies Grove | Treehouse Ruins | Kapre |
| 5 The Forgotten Village | Abandoned St. | Haunted Church | Cursed Mansion | Ghost Lake | White Lady |
| 6 Realm of Darkness | Dark Fortress | Obsidian Bridge | Hellish Plains | Demon Castle | Hari ng Kadiliman |

World 1 (PDF §4 applied to the 5 nodes):

| Stage | Shape | Ends with |
|---|---|---|
| 1-1 Forest Trail | Tutorial run: move, jump, shoot, aim up, first arena, first checkpoint, first rescue | small arena |
| 1-2 Spooky Grove | Mechanic stage: ambush segments from both sides, enemies dropping from the canopy, platforms over gaps | arena |
| 1-3 Witch's Hut | Elite encounter: an **Aswang Matriarch** elite mid-boss; a **hidden route** (secret branch with coins + crystal) | elite fight |
| 1-4 Shadow Woods | The hardest regular stage: long mixed waves of every World 1 enemy, darker backdrop | big arena |
| 1-B Aswang | Short run-up then the **Aswang Queen** boss | boss, then a **reward room** (chest) |

### Enemies (World 1)
From the owner's Aswang sheet: **bat** (weak flier, comes in swarms), **aswang crawler**
(ground runner that lunges), **aswang flier** (hovers, then swoops), **Aswang Matriarch**
(elite: bigger, more HP, mixes lunges with summoning bats). **Aswang Queen** boss:
multi-phase (≥2 phases with a visible change between them), telegraphed attacks, summons.
Duwende/Tikbalang/Kapre/Multo are v2.

### Heroes (3, chosen in the lobby, locked for the stage)
From the owner's sheet; the abilities follow its icons.

| Hero | Role | Shoot (primary) | Skill (cooldown) | Special (limited count) |
|---|---|---|---|---|
| **Totoy Patintero** | Tank / defender | Thrown **tsinelas**: short arc, heavy hit | **Pot-lid Shield Bash**: dash forward, knock back, block shots for a moment | **Patintero Line**: a glowing ring/lane that damages and repels enemies crossing it while he stands in it |
| **Nene Tirador** | Marksman | **Slingshot marbles**: fast, straight, rapid | **Scatter Shot**: 5-marble spread | **Garlic Shot** (bawang + bamboo): big piercing shot, extra damage to aswang-type enemies |
| **Boy Teks & Trumpo** | Mage / support | **Teks cards**: medium speed, light homing | **Spinning Defense**: tops orbit him, blocking shots and hurting what they touch | **Trumpo Storm**: tops bounce along the ground across the screen |

Totoy has the most HP and the shortest reach; Nene the least HP and the best range and fire
rate; Teks sits between. They must feel distinct in the first 30 seconds of play.

### Health and lives (PDF §5, owner: "use our PDF rules")
- **100 HP** (baseline before hero/gear modifiers), **3 lives** per stage attempt.
- **Extra life** for every 100 coins collected within a stage.
- Losing all HP costs a life and respawns you at the latest checkpoint with full HP and a
  short invulnerability.
- **Game over** (no lives left): **Continue** by paying earned coins (cost rises with each
  continue in the same attempt), or **Restart** the stage. Never a paid purchase.

### Lobby (owner's campfire mock-up, Habby-style progression)
The home screen is a **campfire character select**, landscape:
- **Background:** a moonlit forest clearing with a campfire (placeholder art in v1 in the mock's
  palette; the owner's world art replaces it in v2). The game logo top-left.
- **The three heroes sit around the fire** (art from the owner's sheet). The selected hero glows
  with a **"P1" marker** above them; tapping a hero selects them (the active hero).
- **Hero cards** under each hero, framed in the hero's colour (Totoy red, Nene gold, Teks purple):
  face portrait, name, **level**, role, **HP bar**, **power**, one-line description. **No MP**
  (owner: keep cooldowns and Special charges).
- **Right-side menu:** **Inventory** (equipment slots + bag), **Skills** (ability ranks / skill
  points), **Upgrade** (Misteryosong Tao's shop), **Quests** (Ermitanyo), **Settings**, **Exit
  Game** (hidden on web). A red dot on Quests when something is claimable.
- **Top:** coins and crystals.
- **START ADVENTURE** (bottom-right) opens the **world map**.

**Tao** (Upgrade): Misteryosong Tao's stock. Gear bought with coins; rarer gear with crystals.
Stock grows as worlds are cleared (v1: World 1 stock only).

**Ermitanyo** (Quests): main quests (the World 1 story, as short dialogues before 1-1, before the
boss and after it) and side quests (e.g. "free 10 villagers", "clear 1-2 with Nene", "3-star 1-3")
paying XP, coins, crystals or items. He also explains monster weaknesses (e.g. garlic vs aswang) in
a short bestiary.

**World map** (owner's mock-up): the six worlds as panels, each with its 4 stage cards and a boss
card (picture, id, name; stars under cleared stages). World 1 is open; Worlds 2–6 show their names,
stage names and boss but are greyed and locked "coming soon". Tapping an unlocked stage opens a
panel: name, recommended power vs. your power (green ≥, amber <), the active hero, **PLAY**.
Clear a stage to unlock the next; the boss stage unlocks after stage 4. Stage card pictures are
cropped from the owner's world-map image when it is in `docs/concept/`; otherwise flat placeholder
cards in the world's colours.

### App icon
The owner's icon (flaming "H", three hero silhouettes, full moon, castle) becomes the Android
launcher icon, the web favicon/PWA icon and the Godot project icon, once the file is in
`docs/concept/`.

Stars per stage: **clear it**, **lose no lives**, **free every villager** (a stage with no villagers, like the boss stage, gives that star on clear). Stars are only
records and quest targets; they gate nothing in v1.

### Progression and economy (PDF §6)
- **Coins:** picked up in stages, plus a clear reward. Spent at Tao and on continues.
- **XP:** earned by the hero who played the stage; levels give HP/damage and **skill points**
  (ability ranks 1–5).
- **Crystals:** rare (first boss clear, hidden routes, some quests, first 3-star of a stage).
  Spent on Tao's rare stock.
- **No MP** (owner): Skills run on cooldowns; Specials on charges.
- **Equipment:** rarity tiers (Common / Rare / Epic / Legendary) with stat scaling. Comes from
  the reward-room chest, quests and Tao. Each slot can be restricted per hero where the item
  makes no sense on another hero (e.g. a slingshot).
- **No grinding wall:** a player who clears each World 1 stage once, buying nothing, can beat
  the Aswang Queen.

### Saving
Local save, versioned. The old ARPG save is discarded on first launch of the new version (new
save key or version bump with a reset).

### Playtest numbers (PDF §10)
The save keeps per-stage stats: attempts, clears, best and average time, deaths, hero used.
A hidden stats screen (tap the version line 5× on the lobby settings screen) shows them so
the owner can read them after playing on the phone.

## Non-goals (v1)

- Worlds 2–6, their enemies and bosses.
- The owner's world art (backgrounds, tiles, boss, NPC art). Placeholders only.
- Swapping heroes mid-stage, taking a party into a stage, co-op.
- Vehicles.
- In-run random ability picks (Archero's level-up choices). Owner's choice: the RPG layer
  lives in the lobby, between stages; stages are pure run-and-gun with pickups.
- Free 360° aim.
- Filipino-language UI (English UI with Filipino names, as before).
- iOS, accounts, cloud saves, leaderboards.

## Anti-goals (a failure even if it works)

- **Habby's monetisation patterns:** no energy/stamina, no ads, no in-app purchases, no
  daily-login rewards, no gacha, no FOMO timers. The lobby borrows only the layout and the
  stage-select/stars feel.
- A stage that needs grinding to beat.
- A copy of Metal Slug, Archero or Dicero: genre mechanics and lobby pattern only; no names,
  art, levels, UI art or sounds from them.
- A web build that won't load or stutters on a mid-range phone.
- Heroes that feel the same with a different sprite.

## Constraints

- **Godot 4.7.2**, GDScript, **Compatibility renderer** (WebGL 2), as now.
- **Web:** single-threaded export; download under ~40 MB; 30 fps or better on mid-range phone
  browsers, 60 on desktop. **APK:** 60 fps on the Redmi Turbo 3.
- **Deploy:** same pipeline: `release.sh` → Cloudflare Pages (habulan.pages.dev, gzipped wasm
  shim kept); `v*` tag → GitHub Actions APK release. The uncommitted CI work (`ci.yml`,
  `.github/actions/setup-godot`, `tools/smoke.sh`) is kept and committed with this rebuild.
- **Tests:** GUT unit tests for the rules; `tools/smoke.sh` runs every scene headless.
- **Licences:** owner's art is theirs; any added third-party assets are CC0 (or OFL for fonts)
  and listed in `CREDITS.md`. Remove the KayKit entries along with the KayKit files.

## Approaches considered

1. **Rebuild in place in the same repo as a 2D Godot game** *(picked; owner: "use same
   repo")*. Delete the 3D side; keep the Godot setup, deploy pipeline, tests, save system and
   the economy logic in `scripts/core`.
2. **A fresh repo / project:** throws away a working web + APK pipeline for nothing.
3. **A web-first engine (e.g. Phaser):** lighter web download, but loses the APK pipeline and
   everything working in Godot.

**Animation** *(builder's call, owner skipped the question)*: a **cut-out rig**. Cut each
hero's and enemy's side-view turnaround into parts (head, torso, arms, legs, cape/wings/tail)
and animate them in Godot (idle, run, jump, shoot, crouch, hurt, die). The rig sits behind a
small interface so a hero can later be switched to frame-by-frame sprite sheets supplied by
the owner without touching gameplay code.

## What carries over from the old code

| Keep (adapt) | Drop |
|---|---|
| `SaveGame`, `Roster`, `HeroState` (class ids → `totoy`, `nene`, `teks`; slot `amulet` → `accessory`; dungeon clears → stage records), `Stash`, `Item`, `LootRoller` (simplify affixes if they don't earn their keep), `Shop`, `XpCurve`, `Cooldown`, `Db`, `StatBlock`/`HeroStats`, `CombatMath` | Isometric camera, overworld, dungeons, room/overworld builders, KayKit models and assets, `models.gd`, `lighting.gd`, readiness/inspect card, the 3D hero/enemy/skill scripts, old class/skill/dungeon/story data |
| `ui_kit.gd`, dialogue box, pause/result screen ideas, audio manager, SFX and music packs, Lilita One font | Old spec and plan docs (history keeps them) |
| `release.sh`, workflows, export presets (orientation → landscape), GUT | |

## Left to the builder

- Stage layout format (data files vs. Godot scenes) and the placeholder look (flat-colour
  parallax silhouettes in the PDF's palette: moonlit purples, forest greens).
- How sprites are cut from the sheets (background removal, part boundaries, patching hidden
  areas).
- All tuning numbers: damage, fire rates, cooldowns, special counts, enemy HP, coin values,
  continue costs, XP curve, shop prices, recommended power.
- Quest list, dialogue text and bestiary text for World 1.
- The Aswang Matriarch and Aswang Queen attack patterns, within the shapes above.
- Placeholder art for the Queen, Ermitanyo, Misteryosong Tao, villagers and pickups.

## Calls to check (made by me, not the owner)

1. **Stars:** clear / no lives lost / all villagers freed.
2. **Quitting a stage forfeits its rewards.**
3. **Totoy's Special as a "Patintero Line" zone**, read from the blue ring icon on the sheet.
4. **Cut-out rig animation** for heroes and enemies (owner skipped the question).
5. **World 1 enemies:** bat, aswang crawler, aswang flier, Aswang Matriarch elite, all from the
   Aswang sheet.
