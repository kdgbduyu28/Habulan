#!/usr/bin/env bash
# Runs every GUT test, split over a few Godot processes (TEST_JOBS, default 8), and fails if any
# test fails or any script never ran. Each process gets its own HOME, so saves can't collide.
#   tools/test.sh                                 all tests
#   tools/test.sh tests/unit/test_wallet.gd ...   only these files
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
JOBS="${TEST_JOBS:-8}"
OUT="$(mktemp -d)"
cd "$ROOT" || exit 1
# Slowest first, then dealt round, so the parts take about as long as each other.
files=(tests/integration/test_world1.gd tests/integration/test_world2.gd tests/integration/test_world3.gd tests/integration/test_world4.gd tests/integration/test_kapre.gd tests/integration/test_world4_objects.gd tests/integration/test_world5.gd tests/integration/test_world5_objects.gd tests/integration/test_world6.gd tests/integration/test_world6_objects.gd tests/integration/test_world2_objects.gd tests/integration/test_immersion.gd
  tests/integration/test_level_flow.gd tests/integration/test_puzzle_objects.gd tests/integration/test_enemy_roster.gd)
for f in tests/integration/test_*.gd tests/unit/test_*.gd; do
  [[ " ${files[*]} " == *" $f "* ]] || files+=("$f")
done
if (( $# > 0 )); then files=("$@"); fi
if (( JOBS > ${#files[@]} )); then JOBS=${#files[@]}; fi
pids=()
for ((j = 0; j < JOBS; j++)); do
  list=""
  for ((i = j; i < ${#files[@]}; i += JOBS)); do list+="${list:+,}res://${files[i]}"; done
  mkdir -p "$OUT/home$j"
  HOME="$OUT/home$j" "$GODOT" --headless --path "$ROOT" -s addons/gut/gut_cmdln.gd \
    -gconfig= -gtest="$list" -gexit >"$OUT/$j.log" 2>&1 &
  pids+=("$!")
done
failed=0
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
grep -hE "\[Failed\]|SCRIPT ERROR|Parse Error" "$OUT"/*.log | head -40
ran=$(grep -hE "^Scripts " "$OUT"/*.log | awk '{s+=$2} END {print s+0}')
tests=$(grep -hE "^Tests " "$OUT"/*.log | awk '{s+=$2} END {print s+0}')
pass=$(grep -hE "^Passing Tests " "$OUT"/*.log | awk '{s+=$3} END {print s+0}')
echo "scripts $ran/${#files[@]}  tests $tests  passing $pass  (logs: $OUT)"
grep -hE "^Time " "$OUT"/*.log | tr '\n' ' '; echo
[[ "$ran" == "${#files[@]}" && "$tests" == "$pass" && "$failed" == 0 ]]
