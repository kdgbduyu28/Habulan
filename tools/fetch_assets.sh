#!/usr/bin/env bash
#
# Fetch the CC0 assets Habulan uses into assets/. Only the files the game loads are kept,
# so the web build stays small. Safe to re-run (overwrites). Sources and licences are in
# CREDITS.md.
#
#   ./tools/fetch_assets.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
A="$ROOT/assets"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
UA="Mozilla/5.0 (Habulan asset fetch)"

raw() { # repo path dest
  mkdir -p "$(dirname "$3")"
  curl -fsSL -A "$UA" -o "$3" "https://raw.githubusercontent.com/KayKit-Game-Assets/$1/main/$2"
}

# --- KayKit characters (textures are embedded in the .glb files) -------------------------
ADV=KayKit-Character-Pack-Adventures-1.0
ADVP=addons/kaykit_character_pack_adventures
for c in Barbarian Mage Rogue_Hooded Rogue Knight; do
  raw $ADV "$ADVP/Characters/gltf/$c.glb" "$A/kaykit/characters/$c.glb"
done
raw $ADV "$ADVP/LICENSE.txt" "$A/kaykit/characters/LICENSE_adventurers.txt"

SKL=KayKit-Character-Pack-Skeletons-1.0
SKLP=addons/kaykit_character_pack_skeletons
for c in Skeleton_Minion Skeleton_Rogue Skeleton_Warrior Skeleton_Mage; do
  raw $SKL "$SKLP/Characters/gltf/$c.glb" "$A/kaykit/characters/$c.glb"
done
raw $SKL "$SKLP/LICENSE.txt" "$A/kaykit/characters/LICENSE_skeletons.txt"

# --- KayKit weapons (.gltf + .bin share one texture per character) -----------------------
for w in staff crossbow_2handed arrow; do
  raw $ADV "$ADVP/Assets/gltf/$w.gltf" "$A/kaykit/weapons/$w.gltf"
  raw $ADV "$ADVP/Assets/gltf/$w.bin" "$A/kaykit/weapons/$w.bin"
done
for t in mage_texture rogue_texture barbarian_texture; do
  raw $ADV "$ADVP/Assets/gltf/$t.png" "$A/kaykit/weapons/$t.png"
done

# --- KayKit Dungeon Remastered (self-contained .glb) -------------------------------------
DUN=KayKit-Dungeon-Remastered-1.0
DUNP=addons/kaykit_dungeon_remastered/Assets/gltf
for f in floor_tile_large.gltf.glb floor_tile_large_rocks.gltf.glb floor_dirt_large.gltf.glb \
         floor_dirt_large_rocky.gltf.glb wall.gltf.glb wall_cracked.gltf.glb wall_broken.gltf.glb \
         wall_corner.gltf.glb wall_doorway.glb wall_gated.gltf.glb wall_pillar.gltf.glb \
         pillar.gltf.glb pillar_decorated.gltf.glb column.gltf.glb torch_mounted.gltf.glb \
         torch_lit.gltf.glb chest.glb chest_gold.glb barrel_large.gltf.glb barrel_small.gltf.glb \
         box_large.gltf.glb crates_stacked.gltf.glb rubble_large.gltf.glb rubble_half.gltf.glb \
         candle_triple.gltf.glb coin_stack_small.gltf.glb stairs.gltf.glb barrier.gltf.glb \
         trunk_large_A.gltf.glb trunk_medium_A.gltf.glb; do
  raw $DUN "$DUNP/$f" "$A/kaykit/dungeon/${f/.gltf.glb/.glb}"
done
raw $DUN "addons/kaykit_dungeon_remastered/Assets/LICENSE.txt" "$A/kaykit/dungeon/LICENSE.txt"

# --- KayKit Medieval Hexagon (overworld nature + barrio buildings) -----------------------
HEX=KayKit-Medieval-Hexagon-Pack-1.0
HEXP=addons/kaykit_medieval_hexagon_pack/Assets/gltf
hex() { # subdir name
  raw $HEX "$HEXP/$1/$2.gltf" "$A/kaykit/nature/$1/$2.gltf"
  raw $HEX "$HEXP/$1/$2.bin" "$A/kaykit/nature/$1/$2.bin"
}
for n in tree_single_A tree_single_B trees_A_large trees_A_medium trees_A_small trees_B_large \
         trees_B_medium trees_B_small rock_single_A rock_single_B rock_single_C rock_single_D \
         rock_single_E hill_single_A hill_single_B mountain_A mountain_B waterplant_A waterlily_A; do
  hex decoration/nature $n
done
for n in barrel crate_A_big bucket_water flag_red; do hex decoration/props $n; done
for n in building_home_A_red building_home_B_red building_market_red building_well_red \
         building_church_red; do hex buildings/red $n; done
for n in building_bridge_A building_destroyed; do hex buildings/neutral $n; done
for d in decoration/nature decoration/props buildings/red buildings/neutral; do
  raw $HEX "$HEXP/$d/hexagons_medieval.png" "$A/kaykit/nature/$d/hexagons_medieval.png"
done
raw $HEX "addons/kaykit_medieval_hexagon_pack/LICENSE.txt" "$A/kaykit/nature/LICENSE.txt"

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

# Keep only the animations the game uses (~25 of ~90 per character).
python3 -I "$ROOT/tools/strip_glb_anims.py" "$A"/kaykit/characters/*.glb

echo "assets/: $(du -sh "$A" | cut -f1)"
