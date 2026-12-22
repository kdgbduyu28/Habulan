#!/usr/bin/env bash
# Cuts the UI's hero, monster and skill art out of docs/concept/*.webp into assets/ui (needs
# ImageMagick). White touching the crop's edge or a listed seed point becomes transparent, small
# leftover bits go, and the edge is pulled in a pixel so no white fringe shows on dark panels.
#   tools/ui/cut_art.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
H=docs/concept/heroes.webp
M=docs/concept/monsters.webp
TMP="$(mktemp -d)"
# cut <sheet> <w>x<h>+<x>+<y> <out> <min blob px> [seed "x,y" ...]
cut() {
  local sheet=$1 geo=$2 out=$3 area=$4 t; shift 4
  t="$TMP/$(echo "${out%.png}" | tr / _)"
  local seeds=(); local s
  for s in "$@"; do seeds+=(-draw "alpha $s floodfill"); done
  magick "$sheet" -crop "$geo" +repage -bordercolor white -border 3 -alpha set -fuzz 12% -fill none \
    -draw "alpha 0,0 floodfill" ${seeds[@]+"${seeds[@]}"} -shave 3x3 "$t.png"
  magick "$t.png" +profile "*" -alpha extract -threshold 50% -define connected-components:area-threshold="$area" \
    -define connected-components:mean-color=true -connected-components 8 \
    -morphology Erode Diamond:1 -blur 0x0.6 "$t.mask.png"
  magick "$t.png" +profile "*" "$t.mask.png" -alpha off -compose CopyOpacity -composite "$out"
}
A=assets/ui/art; F=assets/ui/faces; S=assets/ui/skills
cut $H 465x512+50+0 $A/totoy.png 900 &
cut $H 460x490+555+25 $A/nene.png 150 294,149 281,127 &
cut $H 505x520+1025+0 $A/teks.png 150 407,280 124,218 97,122 137,148 &
cut $H 150x172+696+660 $F/nene.png 500 &
cut $H 132x158+1040+665 $F/teks.png 500 &
cut $H 146x178+530+650 $F/nene_happy.png 500 &
cut $H 134x146+160+658 $F/totoy.png 500 &
cut $M 215x220+85+95 $F/aswang.png 300 &
cut $M 175x165+425+175 $F/duwende.png 300 &
cut $M 190x190+650+20 $F/tikbalang.png 300 &
cut $M 200x200+1010+10 $F/kapre.png 300 &
cut $M 200x200+1330+40 $F/multo.png 300 &
for spec in "slipper 106x100+396+665" "lid 110x100+394+768" "patintero 122x112+385+874" \
  "marbles 108x104+900+663" "bawang 112x106+898+771" "spark 118x108+894+881" \
  "trumpo 126x108+1400+668" "pog 126x108+1398+775" "card 130x116+1398+880"; do
  read -r n g <<<"$spec"; cut $H "$g" "$S/$n.png" 40 &
done
wait
# Faces become 192 px squares, standing on the bottom edge, so a round frame never squashes them.
for f in "$F"/{totoy,nene,nene_happy,teks,aswang,duwende,tikbalang,kapre,multo}.png; do
  magick "$f" -trim +repage -resize 184x184 -background none -gravity south -extent 192x192 "$f" &
done
wait
