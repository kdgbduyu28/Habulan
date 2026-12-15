# Habulan

A landscape 2D run-and-gun set in Filipino folklore. Pick Totoy, Nene or Teks, run and
jump through the barrios, shoot the halimaws and their kin, rescue villagers, and take on
the bosses at the end of each stage. Spend the coins you earn on gear from Misteryosong Tao
and Ermitanyo's quests; there are no timers, energy or ads. World 1 has four stages.

<p align="center">
  <img src="docs/screenshot.png" alt="Habulan on a desktop browser" width="72%">
  <img src="docs/screenshot-mobile.png" alt="Habulan on a phone" width="22%">
</p>

Built with **Godot 4.7.2** (Compatibility renderer) for Android and the web.

> **Version 0.2.0-alpha.3 (branch `habulan-3d`):** the 3D third-person rewrite. The game boots
> into a campfire lobby (pick a hero, Ermitanyo's journal, Tao's upgrades, equipment,
> settings with control remapping), then a world map; World 1's levels arrive in Plan 4, so
> the dev rooms are playable from the map's "Dev rooms" strip. Mid-level checkpoints autosave
> and the next launch offers to resume. The text below still describes the live 2D v0.1.0.

- Design: [docs/superpowers/specs/2026-11-23-habulan-run-and-gun-design.md](docs/superpowers/specs/2026-11-23-habulan-run-and-gun-design.md)
- World 1 plan: [docs/superpowers/plans/2026-11-23-habulan-world-1.md](docs/superpowers/plans/2026-11-23-habulan-world-1.md)
- Asset credits: [CREDITS.md](CREDITS.md)

## Play

- **Web:** https://habulan.pages.dev (once deployed)
- **Android:** download the APK from [Releases](https://github.com/kdgbduyu28/Habulan/releases)

Controls on desktop: WASD / arrows to move and aim up, S / Down to crouch, K jump,
J shoot, L skill, I special, Esc pause. Gamepad: stick or d-pad, A jump, X shoot, B skill,
Y special, Start pause. On phones, a touch stick and four buttons.

## Develop

```bash
./tools/install_godot.sh    # Godot 4.7.2 + Android/Web export templates (~1 GB)
./tools/fetch_assets.sh     # re-download the CC0 audio and font (already committed)
```

Open the folder in Godot 4.7.2. Content lives in `data/*.json` (heroes, worlds, stages,
enemies, items, affixes, shop, quests, dialogue, rigs). Game rules are pure scripts in
`scripts/core/` (tested), and stages are built in code from that data (`scripts/stage/`).

Run the tests:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit,res://tests/integration -gexit
```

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

Code: MIT (see LICENSE). Assets are CC0 (see CREDITS.md).
