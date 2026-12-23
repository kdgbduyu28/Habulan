#!/usr/bin/env bash
#
# Fetch the CC0 audio and the UI font Habulan uses into assets/.
# Safe to re-run (overwrites). Sources and licences are in CREDITS.md.
#
#   ./tools/fetch_assets.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
A="$ROOT/assets"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
UA="Mozilla/5.0 (Habulan asset fetch)"

# --- Kenney (CC0) via OpenGameArt: RPG sfx, interface sfx --------------------------
oga() { curl -fsSL -A "$UA" -o "$2" "https://opengameart.org/sites/default/files/$1"; }
oga RPGsounds_Kenney.zip "$TMP/rpg.zip"
oga kenney_interfaceSounds.zip "$TMP/ui.zip"
mkdir -p "$TMP/rpg" "$TMP/ui" "$TMP/fonts" "$A/audio/sfx" "$A/audio/music" "$A/fonts"
unzip -q -o "$TMP/rpg.zip" -d "$TMP/rpg"
unzip -q -o "$TMP/ui.zip" -d "$TMP/ui"
pick() { # dir pattern dest
  local f; f="$(find "$1" -iname "$2" -type f | head -1)"
  [[ -n "$f" ]] || { echo "fetch_assets: missing $2 in $1" >&2; exit 1; }
  cp "$f" "$3"
}
pick "$TMP/rpg" "knifeSlice.ogg" "$A/audio/sfx/slash.ogg"
pick "$TMP/rpg" "knifeSlice2.ogg" "$A/audio/sfx/slash2.ogg"
pick "$TMP/rpg" "chop.ogg" "$A/audio/sfx/hit.ogg"
pick "$TMP/rpg" "metalClick.ogg" "$A/audio/sfx/door.ogg"
pick "$TMP/rpg" "handleCoins.ogg" "$A/audio/sfx/coins.ogg"
pick "$TMP/rpg" "bookFlip1.ogg" "$A/audio/sfx/page.ogg"
pick "$TMP/rpg" "drawKnife1.ogg" "$A/audio/sfx/shoot.ogg"
pick "$TMP/rpg" "cloth1.ogg" "$A/audio/sfx/dodge.ogg"
pick "$TMP/rpg" "metalLatch.ogg" "$A/audio/sfx/chest.ogg"
pick "$TMP/rpg" "footstep00.ogg" "$A/audio/sfx/step.ogg"
pick "$TMP/rpg" "beltHandle1.ogg" "$A/audio/sfx/pickup.ogg"
for i in 1 2 3 4; do pick "$TMP/rpg" "cloth$i.ogg" "$A/audio/sfx/cloth_$i.ogg"; done
for i in 1 2 3; do pick "$TMP/rpg" "metalPot$i.ogg" "$A/audio/sfx/pot_$i.ogg"; done
pick "$TMP/ui" "confirmation_001.ogg" "$A/audio/sfx/ui_confirm.ogg"
pick "$TMP/ui" "click_001.ogg" "$A/audio/sfx/ui_click.ogg"
pick "$TMP/ui" "error_004.ogg" "$A/audio/sfx/ui_error.ogg"
pick "$TMP/ui" "maximize_008.ogg" "$A/audio/sfx/level_up.ogg"
pick "$TMP/ui" "glass_002.ogg" "$A/audio/sfx/potion.ogg"
pick "$TMP/ui" "drop_002.ogg" "$A/audio/sfx/skill.ogg"

# --- UI font: Lilita One (SIL Open Font License) ----------------------------------------
curl -fsSL -o "$A/fonts/lilita_one.ttf" https://raw.githubusercontent.com/google/fonts/main/ofl/lilitaone/LilitaOne-Regular.ttf
curl -fsSL -o "$A/fonts/OFL_lilita_one.txt" https://raw.githubusercontent.com/google/fonts/main/ofl/lilitaone/OFL.txt

# --- Music (CC0, beardalaxy on OpenGameArt) ----------------------------------------------
oga magician_village_in_game.ogg "$A/audio/music/overworld.ogg"
oga cave_in_game.ogg "$A/audio/music/dungeon.ogg"

echo "assets/: $(du -sh "$A" | cut -f1)"
