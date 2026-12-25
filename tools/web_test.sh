#!/usr/bin/env bash
# A web build in build/web/<name> with pages that open straight into a level, for trying in a
# browser (serve build/web). Settings can follow the hero:
#   tools/web_test.sh fast 2-1:nene 5-3:teks:shadows=off
#   -> /fast/t-2-1.html and /fast/t-5-3-shadows=off.html; there, `await bench(4000)` times it.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
out="build/web/$1"
shift
mkdir -p "$out"
"$GODOT" --headless --path . --export-release "Web" "$out/index.html" >/dev/null 2>&1
gzip -1 -c "$out/index.wasm" > "$out/index.wasm.gz"
rm "$out/index.wasm"
cp tools/dev/web_bench.js "$out/bench.js"
python3 - "$out" "$@" <<'PY'
import json, sys
out, pages = sys.argv[1], sys.argv[2:]
html = open(out + "/index.html").read()
assert html.count('"args":[]') == 1
for page in pages:
    level, hero, *sets = page.split(":")
    args = ["--", "--test-save", "--no-talk", "--level=" + level, "--hero=" + hero]
    for s in sets:
        k, v = s.split("=")
        args.append("--set=%s:%s" % (k, v if v[0].isdigit() or v in ("true", "false") else '"%s"' % v))
    name = "t-%s.html" % "-".join([level] + sets)
    open(out + "/" + name, "w").write(html.replace('"args":[]', '"args":' + json.dumps(args)).replace("<head>", '<head><script src="bench.js"></script>', 1))
    print(name)
PY
