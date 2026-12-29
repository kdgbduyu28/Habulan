#!/usr/bin/env bash
# The drawing cost of every level at the phone settings, most expensive last.
#   ./tools/survey.sh [--who] [level ...]     SURVEY_JOBS=3
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" WHO=""
if [ "${1:-}" = "--who" ]; then WHO="--who"; shift; fi
LEVELS=("$@")
if [ ${#LEVELS[@]} -eq 0 ]; then
  for f in "$ROOT"/data/levels/[1-6]-*.json; do LEVELS+=("$(basename "$f" .json)"); done
fi
printf '%s\n' "${LEVELS[@]}" | xargs -P "${SURVEY_JOBS:-3}" -I{} bash -c \
  '"$GODOT" --path "$ROOT" --disable-vsync --resolution 1280x720 -s res://tools/dev/survey_draws.gd -- --test-save --level={} --hero=nene $WHO 2>&1 | grep -E "^SURVEY|^  +[0-9]+ draws|ERROR"' \
  | if [ -n "$WHO" ]; then cat; else sort -t'(' -k1,1 | sort -s -n -k8,8; fi
