#!/usr/bin/env bash
# Draws the brush-stroke plates (assets/ui/brush/<style>.png, 512x160 with alpha) in headless Chrome.
#   tools/ui/make_brushes.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
OUT="$PWD/assets/ui/brush"
TMP="$(mktemp -d)"
draw() { # style outer inner seed
  cat >"$TMP/$1.html" <<H
<body style="margin:0;background:transparent"><svg width="512" height="160"><defs>
<filter id="r" x="-10%" y="-20%" width="120%" height="140%"><feTurbulence type="fractalNoise" baseFrequency=".012 .1" numOctaves="3" seed="$4"/><feDisplacementMap in="SourceGraphic" scale="34" xChannelSelector="R" yChannelSelector="G"/></filter></defs>
<path filter="url(#r)" fill="$2" d="M42 24H498L470 142H18Z"/><path filter="url(#r)" fill="$3" d="M54 34H484L460 132H32Z"/></svg></body>
H
  timeout 40 "$CHROME" --headless --disable-gpu --user-data-dir="$TMP/p$1" --window-size=512,160 --hide-scrollbars \
    --default-background-color=00000000 --screenshot="$OUT/$1.png" "file://$TMP/$1.html" >/dev/null 2>&1 || true
}
# The conversation panel: a torn red top edge over ink, 1600x260.
cat >"$TMP/panel.html" <<H
<body style="margin:0;background:transparent"><svg width="1600" height="260"><defs>
<filter id="r" x="-5%" y="-20%" width="110%" height="140%"><feTurbulence type="fractalNoise" baseFrequency=".006 .07" numOctaves="3" seed="9"/><feDisplacementMap in="SourceGraphic" scale="30" xChannelSelector="R" yChannelSelector="G"/></filter></defs>
<path filter="url(#r)" fill="#c9302c" d="M-60 30H1660V340H-60Z"/><path filter="url(#r)" fill="#140a0f" d="M-60 40H1660V340H-60Z"/></svg></body>
H
timeout 40 "$CHROME" --headless --disable-gpu --user-data-dir="$TMP/ppanel" --window-size=1600,260 --hide-scrollbars \
  --default-background-color=00000000 --screenshot="$OUT/panel.png" "file://$TMP/panel.html" >/dev/null 2>&1 || true
draw red "#c9302c" "#0c070a" 4 &
draw gold "#ffb52e" "#0c070a" 4 &
draw pink "#e8468f" "#0c070a" 4 &
draw purple "#7d3fd0" "#0c070a" 4 &
draw green "#3f8a3a" "#0c070a" 4 &
draw blue "#2f63b8" "#0c070a" 4 &
wait
draw ink "#0c070a" "#0c070a" 4 &
draw solid_gold "#0c070a" "#ffb52e" 4 &
draw solid_red "#0c070a" "#c9302c" 4 &
wait
# No empty border, so padding in the game is measured from the stroke itself.
for f in "$OUT"/{red,gold,pink,purple,green,blue,ink,solid_gold,solid_red}.png; do magick "$f" -trim +repage "$f"; done
