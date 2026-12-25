#!/usr/bin/env bash
# Walks a hero through levels with real collision (tools/dev/walk_bot.gd) and prints the snags.
#   tools/walk.sh                 every campaign level as Totoy (about a minute and a half)
#   tools/walk.sh nene 3-1 5-2    these levels as this hero
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ "${1:-}" == "--one" ]]; then
  "$GODOT" --headless --fixed-fps 60 --quit-after 200000 --path "$ROOT" -s res://tools/dev/walk_bot.gd \
    -- --test-save "--level=$3" "--hero=$2" 2>&1 |
    grep -E "snag|free from|TRAP from|put back|WALK|one-way|not reached|SCRIPT ERROR|walk_bot.gd:" | sed "s/^   /$3  /"
  exit 0
fi
hero="${1:-totoy}"
shift || true
levels=("$@")
if (( ${#levels[@]} == 0 )); then
  for w in 1 2 3 4 5 6; do for i in 1 2 3 4 D B; do levels+=("$w-$i"); done; done
fi
printf '%s\n' "${levels[@]}" | xargs -P "${WALK_JOBS:-7}" -n 1 "$ROOT/tools/walk.sh" --one "$hero"
