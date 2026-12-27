# Habulan

A 3D third-person action-adventure set in Filipino folklore, for the browser and Android. Three kids from the
barrio follow the old stories into the places they come from: a haunted forest, the burrows of the duwende, the
Tikbalang's mountain, the Kapre's trees, a drowned village and the dark behind it all.

<p align="center">
  <img src="docs/screenshot.png" alt="The camp, where each level starts" width="80%">
</p>
<p align="center">
  <img src="docs/worlds.jpg" alt="One level from each of the six worlds" width="100%">
</p>

- **Play in the browser:** https://habulan.pages.dev
- **Android:** the APK is in [Releases](https://github.com/kdgbduyu28/Habulan/releases)

There are no ads, timers or purchases, and the game needs no account. Progress is saved on your device.

## The game

- **Three heroes, one per level.** Totoy Patintero blocks with a pot lid and moves heavy things. Nene Tirador shoots
  a slingshot. Boy Teks throws cards, casts and reveals what is hidden. Every level can be finished by any of them, and
  each has one place only they can reach.
- **Six worlds of six levels**: four outdoor levels, a dungeon and a boss. Each world has its own way of moving: bounce
  caps, wind, roots, water.
- **Bosses are people from the stories.** They are fought, then listened to.
- **Skills**: every level gives each hero a point for their own tree (three branches of four skills, each ending in a new move); a reset is free and gives
  every point back.
- **A practice yard**: a list of every move with your own buttons, straw dummies to try them on (one swings back), and
  a board that calls up any enemy you have beaten. Nothing there counts: hearts come back and no potions are used.
- **Back at camp**: Ermitanyo's journal (quests, bestiary, folklore pages), Misteryosong Tao's cart (upgrades, charms,
  supplies) and the world map.
- **Rewards open old places.** Come back to earlier levels with the Wind Hook and the rest.
- **It has an ending**, and after it harder dawn trials and the six nights: all six bosses in a row on one set of
  hearts, with a best time for each hero and a charm for the first win. Then come the long nights, the same six far tougher.

## Controls

| | Keyboard and mouse | Touch |
|---|---|---|
| Move / look | WASD / mouse | left stick / drag on the right |
| Light / heavy attack | left / right mouse button | attack button: tap / hold |
| Jump, use | Space, E | buttons |
| Dodge (hold to sprint) | Shift | dodge button |
| Guard, aim, skill | Q, F, R | buttons |
| Lock on | T | lock button |
| Quick items | 1 to 4 | item buttons |
| Pause | Esc | top right |

Gamepads work too, and keys can be changed in Settings. The first level teaches all of it.

## Develop

Built with **Godot 4.7.2** (Compatibility renderer), GDScript only.

```bash
./tools/install_godot.sh    # Godot 4.7.2 and the export templates (about 1 GB)
./tools/test.sh             # every test, split over 8 processes (or name some test files)
./tools/smoke.sh            # runs every scene headless and fails on any script error
./tools/walk.sh             # a bot walks all 36 levels and says where it gets stuck
./tools/fight.sh            # a bot fights all 6 bosses with each hero, using the touch buttons
./tools/fight.sh --guardians   # ...and the toughest enemy of the other 30 levels; --levels nene: every enemy in them
```

| Folder | What is in it |
|---|---|
| `data/` | everything the game is made of: heroes, enemies, quests, dialogue, and `levels/*.json` (a level is a grid of characters plus markers) |
| `scripts/core/` | the rules, with no scenes: saves, combat numbers, boss decisions, and a solver that proves every level can be finished by every hero |
| `scripts/level/` | the running level: hero, enemies, objects, camera, look and sound |
| `scripts/worlds/` | Worlds 3 to 6, each as one pack |
| `scripts/lobby3d/`, `scripts/ui/` | camp and the menus |
| `tools/dev/` | scripts that draw levels, make sounds, and photograph levels and menus |

- How to add a world: [docs/adding-a-world.md](docs/adding-a-world.md)
- Designs, newest last: [docs/superpowers/specs](docs/superpowers/specs)
- Asset credits: [CREDITS.md](CREDITS.md)

## CI/CD (GitHub Actions)

- **CI** (`.github/workflows/ci.yml`), on every push and pull request: unit tests, the
  scene smoke run, a Web export and a check that no file exceeds Cloudflare's 25 MiB limit.
  The Web build is kept as a run artifact for 7 days.
- **Deploy**, on pushes to `main` after CI passes: the Web build goes to
  https://habulan.pages.dev. It needs the repository secret `CLOUDFLARE_API_TOKEN`
  (Cloudflare Pages: Edit) and the variable `CLOUDFLARE_ACCOUNT_ID`; without them the
  deploy is skipped with a notice.
- **Release** (`.github/workflows/release.yml`), on `v*` tags: tests, then a signed APK and
  a zipped Web build attached to a GitHub Release.
- Both share `.github/actions/setup-godot` (cached Godot 4.7.2 + export templates).

## Release

```bash
./scripts/release.sh              # tests + Web export + deploy to Cloudflare Pages
./scripts/release.sh --no-deploy  # build only (build/web)
./scripts/release.sh --apk        # tag v<version>; GitHub Actions builds the APK into Releases
```

## Licence

Code: MIT (see LICENSE). Assets are CC0 (see CREDITS.md).
