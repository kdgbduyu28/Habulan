#!/usr/bin/env bash
#
# Fetch the CC0 KayKit models Habulan uses (glTF only, no FBX/OBJ/source files) into
# assets/models/kaykit/. Safe to re-run (overwrites). Sources and licences are in CREDITS.md.
#
#   ./tools/fetch_models.sh
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/assets/models/kaykit"
GH="https://github.com/KayKit-Game-Assets"
RAW="https://raw.githubusercontent.com/KayKit-Game-Assets"

# Lists the files under `prefix` in a repo's main branch (GitHub tree API, no auth needed).
list() { # repo prefix
  curl -fsSL "https://api.github.com/repos/KayKit-Game-Assets/$1/git/trees/main?recursive=1" |
    python3 -I -c 'import json,sys; p=sys.argv[1]
for t in json.load(sys.stdin)["tree"]:
    if t["type"]=="blob" and t["path"].startswith(p): print(t["path"])' "$2"
}

fetch() { # repo prefix dest
  mkdir -p "$3"
  local n=0
  while IFS= read -r path; do
    curl -fsSL -o "$3/${path##*/}" "$RAW/$1/main/$path"
    n=$((n + 1))
  done < <(list "$1" "$2")
  echo "$1: $n files"
  curl -fsSL -o "$3/LICENSE.txt" "$RAW/$1/main/LICENSE.txt"
}

fetch KayKit-Character-Pack-Adventures-1.0 \
  addons/kaykit_character_pack_adventures/Characters/gltf/ "$OUT/adventurers"
fetch KayKit-Halloween-Bits-1.0 addons/kaykit_halloween_bits/Assets/gltf/ "$OUT/halloween"
fetch KayKit-Dungeon-Remastered-1.0 addons/kaykit_dungeon_remastered/Assets/gltf/ "$OUT/dungeon"

echo "assets/models/kaykit: $(du -sh "$OUT" | cut -f1)  (sources: $GH)"
