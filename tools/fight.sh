#!/usr/bin/env bash
# Every boss against every hero, played by tools/dev/fight_bot.gd (about a minute).
#   tools/fight.sh                      all 18 fights
#   tools/fight.sh 3-B:nene 6-B:totoy   these
#   tools/fight.sh --guardians          the toughest enemy of each of the 30 other levels
#   tools/fight.sh --levels [hero]      every ordinary enemy of those 30 levels, one after the other
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ "${1:-}" == "--one" ]]; then
  "$GODOT" --headless --fixed-fps 60 --quit-after 60000 --path "$ROOT" -s res://tools/dev/fight_bot.gd \
    -- --test-save "--level=${2%:*}" "--hero=${2#*:}" ${FIGHT_ARGS:-} 2>&1 |
    grep -E "FIGHT|^LEVEL|^   hit|^   fell|SCRIPT ERROR|fight_bot.gd:|bot_pad.gd:|Parse Error"
  exit 0
fi
fights=("$@")
if [[ "${1:-}" == "--guardians" ]]; then
  fights=()
  for w in 1 2 3 4 5 6; do for i in 1 2 3 4 D; do for h in totoy nene teks; do fights+=("$w-$i:$h"); done; done; done
fi
if [[ "${1:-}" == "--levels" ]]; then
  fights=()
  export FIGHT_ARGS="--brawl ${FIGHT_ARGS:-}"
  for w in 1 2 3 4 5 6; do for i in 1 2 3 4 D; do fights+=("$w-$i:${2:-nene}"); done; done
fi
if (( ${#fights[@]} == 0 )); then
  for w in 1 2 3 4 5 6; do for h in totoy nene teks; do fights+=("$w-B:$h"); done; done
fi
printf '%s\n' "${fights[@]}" | xargs -P "${FIGHT_JOBS:-7}" -n 1 "$ROOT/tools/fight.sh" --one | sort
