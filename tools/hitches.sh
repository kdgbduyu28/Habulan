#!/usr/bin/env bash
# The slowest frames of played fights, and what was made or thrown away in them. HITCH_JOBS=3
#   tools/hitches.sh                     the bosses, and one ordinary level a world
#   tools/hitches.sh 3-B:nene 6-2:totoy  these
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ "${1:-}" == "--one" ]]; then
  brawl="--brawl"; [[ "$2" == *-B:* ]] && brawl="--once"
  "$GODOT" --headless --fixed-fps 60 --quit-after 9000 --path "$ROOT" -s res://tools/dev/fight_bot.gd \
    -- --test-save --once --hitches "$brawl" "--level=${2%:*}" "--hero=${2#*:}" 2>&1 |
    grep -E "^HITCH|^  hitch|SCRIPT ERROR|Parse Error"
  exit 0
fi
runs=("$@")
if (( ${#runs[@]} == 0 )); then
  runs=(1-B:nene 2-B:totoy 3-B:teks 4-B:nene 5-B:totoy 6-B:teks 1-2:totoy 2-3:teks 3-2:nene 4-3:totoy 5-2:teks 6-3:nene)
fi
printf '%s\n' "${runs[@]}" | xargs -P "${HITCH_JOBS:-3}" -n 1 "$ROOT/tools/hitches.sh" --one
