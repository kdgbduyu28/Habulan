# Habulan

A short-session mobile action RPG set in Filipino folklore. Roam the field, walk up to a
dungeon, check whether your heroes are ready, and go in when you are. Your hero
auto-attacks; you tap skills, dodge and drink potions. Three heroes (Barbarian, Mage, Archer),
each with their own story through the same dungeons, share one bag of Diablo-style loot.

Portrait, fixed isometric camera, low-poly KayKit art. Built with **Godot 4.7.2**
(Compatibility renderer) for Android and the web.

- Design: [docs/superpowers/specs/2026-11-20-habulan-design.md](docs/superpowers/specs/2026-11-20-habulan-design.md)
- First playable slice plan: [docs/superpowers/plans/2026-11-20-habulan-first-slice.md](docs/superpowers/plans/2026-11-20-habulan-first-slice.md)
- Asset credits: [CREDITS.md](CREDITS.md)

## Play

- **Web:** https://habulan.pages.dev (once deployed)
- **Android:** download the APK from [Releases](https://github.com/kdgbduyu28/Habulan/releases)

Controls on desktop: WASD / arrows to move, 1 2 3 skills, Space dodge, Q potion,
E interact, Esc pause.

## Develop

```bash
./tools/install_godot.sh    # Godot 4.7.2 + Android/Web export templates (~1 GB)
./tools/fetch_assets.sh     # re-download the CC0 assets (already committed)
```

Open the folder in Godot 4.7.2. Content lives in `data/*.json` (classes, skills, enemies,
dungeons, items, affixes, legendaries, NPCs) and `data/story/<hero>.json`. Game rules are
pure scripts in `scripts/core/` (tested), and scenes are built in code from that data
(`scripts/game/`, `scripts/ui/`).

Run the tests:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

Performance check scene: `scenes/debug/perf_spike.tscn` (20 enemies + FPS overlay).

Smoke-run every scene headless (fails on any script error):

```bash
./tools/smoke.sh
```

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

Assets are CC0 (see CREDITS.md). A licence for the code has not been chosen yet.
