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

# Known-benign engine ERROR lines to ignore (extended-regex alternation, e.g. "foo|bar").
# Start empty: every ERROR: line fails the run until it is judged benign and listed here.
ALLOW_ERRORS="${SMOKE_ALLOW_ERRORS:-}"
PATTERN="SCRIPT ERROR|Parse Error|Compile Error|^ERROR:"

# A stale .godot class cache (new class_names, new PNGs) breaks scene loads; re-import first.
# Like CI, tolerate a non-zero exit from the import itself.
"$GODOT" --headless --path "$ROOT" --import >"$LOGDIR/import.log" 2>&1 || true

# scene path | extra user args
SCENES=(
  "res://scenes/main.tscn|"
  "res://scenes/lobby3d.tscn|"
  "res://scenes/level.tscn|--level=dev-room --hero=totoy"
  "res://scenes/level.tscn|--level=dev-room --hero=nene"
  "res://scenes/level.tscn|--level=dev-room --hero=teks"
  "res://scenes/level.tscn|--level=dev-puzzles --hero=totoy"
  "res://scenes/level.tscn|--level=dev-puzzles --hero=nene"
  "res://scenes/level.tscn|--level=dev-puzzles --hero=teks"
  "res://scenes/level.tscn|--level=dev-enemies --hero=totoy"
  "res://scenes/level.tscn|--level=dev-enemies --hero=nene"
  "res://scenes/level.tscn|--level=dev-enemies --hero=teks"
  "res://scenes/level.tscn|--level=yard --hero=totoy"
  "res://scenes/level.tscn|--level=yard --hero=teks"
  "res://scenes/level.tscn|--level=1-1 --hero=totoy"
  "res://scenes/level.tscn|--level=1-1 --hero=nene"
  "res://scenes/level.tscn|--level=1-1 --hero=teks"
  "res://scenes/level.tscn|--level=1-2 --hero=totoy"
  "res://scenes/level.tscn|--level=1-3 --hero=totoy"
  "res://scenes/level.tscn|--level=1-4 --hero=totoy"
  "res://scenes/level.tscn|--level=1-D --hero=totoy"
  "res://scenes/level.tscn|--level=1-B --hero=totoy"
  "res://scenes/level.tscn|--level=1-B --hero=nene"
  "res://scenes/level.tscn|--level=1-B --hero=teks"
  "res://scenes/level.tscn|--level=2-1 --hero=totoy"
  "res://scenes/level.tscn|--level=2-2 --hero=nene"
  "res://scenes/level.tscn|--level=2-3 --hero=teks"
  "res://scenes/level.tscn|--level=2-4 --hero=totoy"
  "res://scenes/level.tscn|--level=2-D --hero=nene"
  "res://scenes/level.tscn|--level=2-B --hero=totoy"
  "res://scenes/level.tscn|--level=2-B --hero=nene"
  "res://scenes/level.tscn|--level=2-B --hero=teks"
  "res://scenes/level.tscn|--level=3-1 --hero=totoy"
  "res://scenes/level.tscn|--level=3-2 --hero=nene"
  "res://scenes/level.tscn|--level=3-3 --hero=teks"
  "res://scenes/level.tscn|--level=3-4 --hero=totoy"
  "res://scenes/level.tscn|--level=3-D --hero=nene"
  "res://scenes/level.tscn|--level=3-B --hero=totoy"
  "res://scenes/level.tscn|--level=3-B --hero=teks"
  "res://scenes/level.tscn|--level=4-1 --hero=totoy"
  "res://scenes/level.tscn|--level=4-2 --hero=nene"
  "res://scenes/level.tscn|--level=4-3 --hero=teks"
  "res://scenes/level.tscn|--level=4-4 --hero=totoy"
  "res://scenes/level.tscn|--level=4-D --hero=nene"
  "res://scenes/level.tscn|--level=4-B --hero=totoy"
  "res://scenes/level.tscn|--level=4-B --hero=teks"
  "res://scenes/level.tscn|--level=5-1 --hero=totoy"
  "res://scenes/level.tscn|--level=5-2 --hero=nene"
  "res://scenes/level.tscn|--level=5-3 --hero=teks"
  "res://scenes/level.tscn|--level=5-4 --hero=totoy"
  "res://scenes/level.tscn|--level=5-D --hero=nene"
  "res://scenes/level.tscn|--level=5-B --hero=totoy"
  "res://scenes/level.tscn|--level=5-B --hero=teks"
  "res://scenes/level.tscn|--level=6-1 --hero=totoy"
  "res://scenes/level.tscn|--level=6-2 --hero=nene"
  "res://scenes/level.tscn|--level=6-3 --hero=teks"
  "res://scenes/level.tscn|--level=6-4 --hero=totoy"
  "res://scenes/level.tscn|--level=6-D --hero=nene"
  "res://scenes/level.tscn|--level=6-B --hero=totoy"
  "res://scenes/level.tscn|--level=6-B --hero=teks"
)

# SMOKE_ONLY="level=3-|lobby" runs only the entries that match.
if [[ -n "${SMOKE_ONLY:-}" ]]; then
  picked=()
  for entry in "${SCENES[@]}"; do [[ "$entry" =~ $SMOKE_ONLY ]] && picked+=("$entry"); done
  SCENES=("${picked[@]}")
fi

# On Linux (CI) this also keeps user:// itself away from any real save.
export XDG_DATA_HOME="$(mktemp -d)"

# Runs one entry; prints ok/FAIL and returns 1 on a hit.
run_one() {
  local entry="$1" scene args name log hits
  scene="${entry%%|*}"
  args="${entry#*|}"
  name="$(basename "$scene" .tscn)${args:+-${args#--}}"
  log="$LOGDIR/$name.log"
  # --test-save: Game keeps an in-memory save and never writes user:// (macOS included).
  "$GODOT" --headless --path "$ROOT" --quit-after "$FRAMES" "$scene" -- $args --test-save >"$log" 2>&1
  hits="$(grep -E "$PATTERN" "$log" || true)"
  if [[ -n "$ALLOW_ERRORS" ]]; then
    hits="$(printf '%s\n' "$hits" | grep -vE "$ALLOW_ERRORS" || true)"
  fi
  if [[ -n "$hits" ]]; then
    printf 'FAIL  %s\n%s\n' "$name" "$(printf '%s\n' "$hits" | awk '!seen[$0]++' | head -20)"
    return 1
  fi
  echo "ok    $name"
}

# The scenes don't share anything on disk, so a few run at once (SMOKE_JOBS, default 4).
JOBS="${SMOKE_JOBS:-4}"
failed=0
pids=()
for entry in "${SCENES[@]}"; do
  if (( ${#pids[@]} >= JOBS )); then
    wait "${pids[0]}" || failed=1
    pids=("${pids[@]:1}")
  fi
  run_one "$entry" &
  pids+=("$!")
done
for pid in "${pids[@]}"; do
  wait "$pid" || failed=1
done

exit $failed
