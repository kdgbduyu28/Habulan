#!/usr/bin/env bash
# Milliseconds of game logic a frame, for every level (or the ones named). LOGIC_JOBS=4
#   ./tools/time_logic.sh [--who] [level ...]
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" WHO=""
if [ "${1:-}" = "--who" ]; then WHO="--who"; shift; fi
LEVELS=("$@")
if [ ${#LEVELS[@]} -eq 0 ]; then
  for f in "$ROOT"/data/levels/[1-6]-*.json; do LEVELS+=("$(basename "$f" .json)"); done
fi
printf '%s\n' "${LEVELS[@]}" | xargs -P "${LOGIC_JOBS:-4}" -I{} bash -c \
  '"$GODOT" --headless --fixed-fps 60 --quit-after 20000 --path "$ROOT" -s res://tools/dev/time_logic.gd -- --test-save --level={} --hero=nene $WHO 2>&1 | grep -E "^LOGIC|^  all|^  dozing|^  without|SCRIPT ERROR"'
