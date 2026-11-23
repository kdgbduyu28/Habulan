#!/usr/bin/env bash
#
# Smoke test: run every scene headless for a few hundred frames and fail on any script
# error (parse errors, null access, bad calls). Catches the scene code the unit tests
# don't reach.
#
#   ./tools/smoke.sh                # uses /Applications/Godot.app or $GODOT
#
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
FRAMES="${SMOKE_FRAMES:-600}"
LOGDIR="${SMOKE_LOGS:-$ROOT/build/smoke}"
mkdir -p "$LOGDIR"

# scene path | extra user args
SCENES=(
  "res://scenes/lobby.tscn|"
  "res://scenes/stage.tscn|--stage=1-1"
  "res://scenes/stage.tscn|--stage=1-2"
  "res://scenes/stage.tscn|--stage=1-3"
  "res://scenes/stage.tscn|--stage=1-4"
  "res://scenes/stage.tscn|--stage=1-B"
)

# On Linux (CI) this keeps smoke runs away from any real save.
export XDG_DATA_HOME="$(mktemp -d)"

failed=0
for entry in "${SCENES[@]}"; do
  scene="${entry%%|*}"
  args="${entry#*|}"
  name="$(basename "$scene" .tscn)${args:+-${args#--}}"
  log="$LOGDIR/$name.log"
  if [[ -n "$args" ]]; then
    "$GODOT" --headless --path "$ROOT" --quit-after "$FRAMES" "$scene" -- $args >"$log" 2>&1
  else
    "$GODOT" --headless --path "$ROOT" --quit-after "$FRAMES" "$scene" >"$log" 2>&1
  fi
  if grep -qE "SCRIPT ERROR|Parse Error|Compile Error" "$log"; then
    echo "FAIL  $name"
    grep -E "SCRIPT ERROR|Parse Error|Compile Error" -A2 "$log" | awk '!seen[$0]++' | head -20
    failed=1
  else
    echo "ok    $name"
  fi
done

exit $failed
