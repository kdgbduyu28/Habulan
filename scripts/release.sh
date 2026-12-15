#!/usr/bin/env bash
#
# Build Habulan for the web and deploy it to Cloudflare Pages, or tag an APK release.
#
#   ./scripts/release.sh               # run tests, export Web, deploy to habulan.pages.dev
#   ./scripts/release.sh --no-deploy   # tests + Web export only (build/web)
#   ./scripts/release.sh --no-tests    # skip the unit tests
#   ./scripts/release.sh --apk         # Android: tag + push; GitHub builds the APK into Releases
#   ./scripts/release.sh --apk=v0.2.0  # same, with an explicit version (default: project.godot)
#
# Same Cloudflare flow as presyo/pabili. Locally wrangler uses your login; in CI it uses
# CLOUDFLARE_API_TOKEN / CLOUDFLARE_ACCOUNT_ID.

set -euo pipefail

PROJECT="${PAGES_PROJECT:-habulan}"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
WRANGLER=(npx --yes wrangler@4)
export WRANGLER_SEND_METRICS=false

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEPLOY=true
TESTS=true
APK=false
APK_TAG=

for arg in "$@"; do
  case "$arg" in
    --no-deploy) DEPLOY=false ;;
    --no-tests)  TESTS=false ;;
    --apk)       APK=true ;;
    --apk=*)     APK=true; APK_TAG="${arg#--apk=}" ;;
    -h|--help)   sed -n '3,13p' "$0"; exit 0 ;;
    *) echo "release.sh: unknown option '$arg'" >&2; exit 2 ;;
  esac
done

version() {
  sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/project.godot" | head -1
}

release_apk() {
  local tag="$1"
  cd "$ROOT"
  [[ -n "$tag" ]] || tag="v$(version)"
  [[ "$tag" == v* ]] || tag="v$tag"
  if ! git remote get-url origin >/dev/null 2>&1; then
    echo "release.sh: no GitHub remote yet; add one and push first" >&2
    exit 1
  fi
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    echo "release.sh: commit your changes first; the APK is built from GitHub, not this folder" >&2
    exit 1
  fi
  git fetch --quiet origin
  if ! git merge-base --is-ancestor HEAD '@{u}' 2>/dev/null; then
    echo "release.sh: push this branch first (git push); the APK is built from GitHub" >&2
    exit 1
  fi
  if git rev-parse --quiet --verify "refs/tags/$tag" >/dev/null \
      || git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
    echo "release.sh: tag $tag already exists; bump config/version in project.godot" >&2
    exit 1
  fi
  git tag -a "$tag" -m "Habulan $tag"
  git push origin "$tag"
  echo "Pushed $tag. GitHub Actions is building the APK:"
  echo "  https://github.com/kdgbduyu28/Habulan/actions"
}

if $APK; then
  release_apk "$APK_TAG"
  exit 0
fi

cd "$ROOT"
[[ -x "$GODOT" ]] || { echo "release.sh: Godot not found at $GODOT (run tools/install_godot.sh)" >&2; exit 1; }

echo "==> Importing assets"
"$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true

if $TESTS; then
  echo "==> Unit tests"
  "$GODOT" --headless --path "$ROOT" -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit,res://tests/integration -gexit
fi

echo "==> Exporting Web build"
rm -rf build/web
mkdir -p build/web
"$GODOT" --headless --path "$ROOT" --export-release "Web" build/web/index.html
# Cloudflare Pages caps files at 25 MiB and the engine .wasm is ~40 MB, so ship it gzipped
# (~9 MB). A tiny fetch shim in the page head (export_presets.cfg head_include) unzips it.
gzip -9 -c build/web/index.wasm > build/web/index.wasm.gz
rm build/web/index.wasm
cat > build/web/_headers <<'EOF'
/*
  Strict-Transport-Security: max-age=31536000; includeSubDomains
  X-Content-Type-Options: nosniff
  Referrer-Policy: strict-origin-when-cross-origin
  X-Frame-Options: DENY
  Permissions-Policy: camera=(), microphone=(), geolocation=()
  Content-Security-Policy-Report-Only: default-src 'self'; script-src 'self' 'wasm-unsafe-eval' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self'; worker-src 'self' blob:; manifest-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'; report-uri https://timothy-borja.pages.dev/api/report/csp; report-to csp
  Reporting-Endpoints: csp="https://timothy-borja.pages.dev/api/report/csp"
  Cache-Control: public, max-age=600
/*.wasm.gz
  Content-Type: application/octet-stream
  Cache-Control: public, max-age=86400
/*.pck
  Cache-Control: public, max-age=600
EOF
echo "Web build: $(du -sh build/web | cut -f1)"

if $DEPLOY; then
  echo "==> Deploying to Cloudflare Pages ($PROJECT)"
  # Newer wrangler delegates `pages project create` to Workers and fails on a plain static
  # folder; --force keeps it a Pages project (same as upa/scripts/release.sh).
  if ! "${WRANGLER[@]}" pages project list </dev/null 2>/dev/null | grep -q "│ ${PROJECT} "; then
    "${WRANGLER[@]}" pages project create "$PROJECT" --production-branch main --force </dev/null
  fi
  "${WRANGLER[@]}" pages deploy build/web --project-name "$PROJECT" --branch main --commit-dirty=true </dev/null
  domain="$("${WRANGLER[@]}" pages project list </dev/null 2>/dev/null | awk -F'│' -v p="$PROJECT" '{gsub(/ /,"",$2)} $2==p {gsub(/ /,"",$3); print $3}')"
  echo "Live: https://${domain:-${PROJECT}.pages.dev}"
fi
