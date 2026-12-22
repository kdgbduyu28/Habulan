#!/usr/bin/env bash
# Builds the app icons from the concept art (needs ImageMagick): Totoy under the blood moon. Writes icon.png and the Android launcher icons in assets/icon/.
set -euo pipefail
cd "$(dirname "$0")/../.."
T="$(mktemp -d)"; O=assets/icon; mkdir -p "$O"
# cut WxH+X+Y sheet out: crops a figure and clears the white around it.
cut() {
  magick "$2" -crop "$1" +repage -bordercolor white -border 2 -alpha set -fuzz 9% \
    -fill none -draw 'alpha 0,0 floodfill' -shave 2x2 "$T/c.png"
  magick "$T/c.png" \( +clone -alpha extract -morphology Erode Disk:1 -blur 0x0.6 \) \
    -compose CopyOpacity -composite "$3"
}
cut 470x500+45+0 docs/concept/heroes.webp "$T/totoy.png"
# The scrap of white shut in between his leg and the lid.
magick "$T/totoy.png" -fuzz 32% -fill none -draw 'alpha 338,350 floodfill' "$T/totoy.png"
# Night sky, a big blood moon with a glow and three seas.
magick -size 1024x1024 radial-gradient:'#d6352f'-'#2a0a1c' \
  \( -size 1024x1024 xc:none -fill '#ff9a52' -draw 'circle 512,480 512,60' -blur 0x36 \) -composite \
  -fill '#ffbd72' -draw 'circle 512,480 512,75' \
  -fill '#f39a5a99' -draw 'circle 225,470 225,405' -draw 'circle 790,250 790,205' -draw 'circle 860,600 860,560' "$T/sky.png"
hero() { # width, out
  magick "$T/totoy.png" -filter Lanczos -resize "$1x" -unsharp 0x1.2+0.6 "$T/h.png"
  magick "$T/h.png" \( +clone -background '#2a0812' -shadow 90x12+0+8 \) +swap -background none -layers merge +repage "$2"
}
hero 1000 "$T/hero.png"
magick "$T/sky.png" "$T/hero.png" -gravity center -geometry +0+70 -composite "$T/full.png"
magick "$T/full.png" -resize 512x512 -strip docs/icon_square.png       # portfolio, stores
magick -size 512x512 xc:black -fill white -draw 'roundrectangle 0,0 511,511 112,112' "$T/mask.png"
magick docs/icon_square.png "$T/mask.png" -alpha off -compose CopyOpacity -composite -colors 256 icon.png  # web, desktop
magick icon.png -resize 192x192 "$O/launcher_192.png"
# Adaptive icon: launchers keep only the middle two thirds, whatever shape they cut.
magick "$T/sky.png" -resize 432x432 -strip "$O/adaptive_background_432.png"
hero 296 "$T/small.png"
magick -size 432x432 xc:none "$T/small.png" -gravity center -geometry +0+8 -composite -strip "$O/adaptive_foreground_432.png"
rm -rf "$T"
